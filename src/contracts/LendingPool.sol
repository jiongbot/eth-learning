// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title LendingPool
 * @dev 借贷池合约 - 学习 DeFi 借贷协议
 * 
 * 核心机制：
 * - 存款人存入代币获得利息
 * - 借款人超额抵押借款
 * - 清算机制保护协议
 */
contract LendingPool {
    using SafeERC20 for IERC20;
    
    // ============ 数据结构 ============
    
    struct Reserve {
        IERC20 token;
        uint256 totalDeposits;
        uint256 totalBorrows;
        uint256 liquidityRate;      // 存款利率（年化，基点）
        uint256 borrowRate;         // 借款利率（年化，基点）
        uint256 lastUpdateTime;
    }
    
    struct UserDeposit {
        uint256 amount;
        uint256 interestIndex;
    }
    
    struct UserBorrow {
        uint256 amount;
        uint256 interestIndex;
        uint256 collateralAmount;
    }
    
    // ============ 状态变量 ============
    
    // 储备池
    mapping(address => Reserve) public reserves;
    address[] public reserveList;
    
    // 用户存款
    mapping(address => mapping(address => UserDeposit)) public userDeposits;
    
    // 用户借款
    mapping(address => mapping(address => UserBorrow)) public userBorrows;
    
    // 全局参数
    uint256 public constant LTV = 7500;           // 75% 贷款价值比
    uint256 public constant LIQUIDATION_THRESHOLD = 8000;  // 80% 清算阈值
    uint256 public constant LIQUIDATION_BONUS = 500;       // 5% 清算奖励
    uint256 public constant BASE_RATE = 200;      // 2% 基础利率
    
    // ============ 事件 ============
    
    event Deposit(address indexed user, address indexed token, uint256 amount);
    event Withdraw(address indexed user, address indexed token, uint256 amount);
    event Borrow(address indexed user, address indexed token, uint256 amount);
    event Repay(address indexed user, address indexed token, uint256 amount);
    event Liquidation(
        address indexed liquidator,
        address indexed user,
        address indexed debtToken,
        uint256 debtToCover
    );
    
    // ============ 错误 ============
    
    error ReserveAlreadyExists();
    error ReserveNotExists();
    error InsufficientCollateral();
    error InsufficientLiquidity();
    error HealthFactorTooLow();
    error NotLiquidatable();
    error TransferFailed();
    
    // ============ 管理员功能 ============
    
    function addReserve(address _token) external {
        if (address(reserves[_token].token) != address(0)) {
            revert ReserveAlreadyExists();
        }
        
        reserves[_token] = Reserve({
            token: IERC20(_token),
            totalDeposits: 0,
            totalBorrows: 0,
            liquidityRate: 300,  // 3%
            borrowRate: 500,     // 5%
            lastUpdateTime: block.timestamp
        });
        
        reserveList.push(_token);
    }
    
    // ============ 存款功能 ============
    
    function deposit(address _token, uint256 _amount) external {
        Reserve storage reserve = reserves[_token];
        if (address(reserve.token) == address(0)) revert ReserveNotExists();
        
        reserve.token.safeTransferFrom(msg.sender, address(this), _amount);
        
        UserDeposit storage userDeposit = userDeposits[msg.sender][_token];
        userDeposit.amount += _amount;
        
        reserve.totalDeposits += _amount;
        
        emit Deposit(msg.sender, _token, _amount);
    }
    
    function withdraw(address _token, uint256 _amount) external {
        Reserve storage reserve = reserves[_token];
        UserDeposit storage userDeposit = userDeposits[msg.sender][_token];
        
        if (userDeposit.amount < _amount) revert InsufficientLiquidity();
        
        // 检查取款后健康因子
        userDeposit.amount -= _amount;
        if (getHealthFactor(msg.sender) < 1e18) {
            revert HealthFactorTooLow();
        }
        
        reserve.totalDeposits -= _amount;
        reserve.token.safeTransfer(msg.sender, _amount);
        
        emit Withdraw(msg.sender, _token, _amount);
    }
    
    // ============ 借款功能 ============
    
    function borrow(address _token, uint256 _amount) external {
        Reserve storage reserve = reserves[_token];
        if (address(reserve.token) == address(0)) revert ReserveNotExists();
        
        // 更新借款记录
        UserBorrow storage userBorrow = userBorrows[msg.sender][_token];
        userBorrow.amount += _amount;
        
        // 检查健康因子
        if (getHealthFactor(msg.sender) < 1e18) {
            revert InsufficientCollateral();
        }
        
        reserve.totalBorrows += _amount;
        reserve.token.safeTransfer(msg.sender, _amount);
        
        emit Borrow(msg.sender, _token, _amount);
    }
    
    function repay(address _token, uint256 _amount) external {
        Reserve storage reserve = reserves[_token];
        UserBorrow storage userBorrow = userBorrows[msg.sender][_token];
        
        uint256 repayAmount = _amount > userBorrow.amount ? userBorrow.amount : _amount;
        
        reserve.token.safeTransferFrom(msg.sender, address(this), repayAmount);
        
        userBorrow.amount -= repayAmount;
        reserve.totalBorrows -= repayAmount;
        
        emit Repay(msg.sender, _token, repayAmount);
    }
    
    // ============ 清算功能 ============
    
    function liquidate(
        address _user,
        address _debtToken,
        uint256 _debtToCover
    ) external {
        if (getHealthFactor(_user) >= 1e18) {
            revert NotLiquidatable();
        }
        
        Reserve storage debtReserve = reserves[_debtToken];
        UserBorrow storage userBorrow = userBorrows[_user][_debtToken];
        
        // 计算可以清算的金额
        uint256 maxDebtToCover = userBorrow.amount;
        uint256 actualDebtToCover = _debtToCover > maxDebtToCover ? maxDebtToCover : _debtToCover;
        
        // 计算清算人获得的抵押品（有奖励）
        uint256 collateralToLiquidator = (actualDebtToCover * (10000 + LIQUIDATION_BONUS)) / 10000;
        
        // 清算人支付债务
        debtReserve.token.safeTransferFrom(msg.sender, address(this), actualDebtToCover);
        
        // 减少用户债务
        userBorrow.amount -= actualDebtToCover;
        debtReserve.totalBorrows -= actualDebtToCover;
        
        // 转移抵押品给清算人（简化版，实际应从抵押品池转移）
        // 这里假设抵押品是 ETH
        (bool success, ) = payable(msg.sender).call{value: collateralToLiquidator}("");
        if (!success) revert TransferFailed();
        
        emit Liquidation(msg.sender, _user, _debtToken, actualDebtToCover);
    }
    
    // ============ 查询功能 ============
    
    function getHealthFactor(address _user) public view returns (uint256) {
        uint256 totalCollateralValue = getUserCollateralValue(_user);
        uint256 totalBorrowValue = getUserBorrowValue(_user);
        
        if (totalBorrowValue == 0) return type(uint256).max;
        
        return (totalCollateralValue * 1e18) / totalBorrowValue;
    }
    
    function getUserCollateralValue(address _user) public view returns (uint256) {
        uint256 totalValue = 0;
        
        for (uint256 i = 0; i < reserveList.length; i++) {
            address token = reserveList[i];
            UserDeposit storage deposit = userDeposits[_user][token];
            
            // 简化：假设所有代币价格相同（1:1）
            totalValue += deposit.amount;
        }
        
        return totalValue;
    }
    
    function getUserBorrowValue(address _user) public view returns (uint256) {
        uint256 totalValue = 0;
        
        for (uint256 i = 0; i < reserveList.length; i++) {
            address token = reserveList[i];
            UserBorrow storage borrow = userBorrows[_user][token];
            totalValue += borrow.amount;
        }
        
        return totalValue;
    }
    
    function getUserAccountData(address _user) external view returns (
        uint256 totalCollateral,
        uint256 totalBorrow,
        uint256 availableBorrow,
        uint256 healthFactor,
        bool liquidatable
    ) {
        totalCollateral = getUserCollateralValue(_user);
        totalBorrow = getUserBorrowValue(_user);
        availableBorrow = (totalCollateral * LTV) / 10000 - totalBorrow;
        healthFactor = getHealthFactor(_user);
        liquidatable = healthFactor < 1e18;
    }
    
    receive() external payable {}
}
