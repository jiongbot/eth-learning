// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title TokenSwap
 * @dev 代币交换合约 - 学习 DEX 基础原理
 * 
 * 学习要点：
 * - AMM（自动做市商）基础
 * - 恒定乘积公式：x * y = k
 * - 滑点计算
 * - 流动性池
 * 
 * 简化版 Uniswap V1 原理
 */
contract TokenSwap {
    using SafeERC20 for IERC20;
    
    // ============ 状态变量 ============
    
    // 代币合约
    IERC20 public tokenA;
    IERC20 public tokenB;
    
    // 储备量
    uint256 public reserveA;
    uint256 public reserveB;
    
    // 流动性代币总量
    uint256 public totalLiquidity;
    
    // 用户流动性份额
    mapping(address => uint256) public liquidity;
    
    // 手续费（基点，30 = 0.3%）
    uint256 public constant FEE = 30;
    uint256 public constant FEE_DENOMINATOR = 10000;
    
    // ============ 事件 ============
    
    event LiquidityAdded(
        address indexed provider,
        uint256 amountA,
        uint256 amountB,
        uint256 liquidityMinted
    );
    event LiquidityRemoved(
        address indexed provider,
        uint256 amountA,
        uint256 amountB,
        uint256 liquidityBurned
    );
    event TokenSwapped(
        address indexed user,
        address tokenIn,
        uint256 amountIn,
        address tokenOut,
        uint256 amountOut
    );
    event Sync(uint256 reserveA, uint256 reserveB);
    
    // ============ 错误定义 ============
    
    error InvalidToken();
    error InsufficientLiquidity();
    error InsufficientInputAmount();
    error InsufficientOutputAmount();
    error TransferFailed();
    
    // ============ 构造函数 ============
    
    constructor(address _tokenA, address _tokenB) {
        if (_tokenA == address(0) || _tokenB == address(0)) revert InvalidToken();
        tokenA = IERC20(_tokenA);
        tokenB = IERC20(_tokenB);
    }
    
    // ============ 流动性管理 ============
    
    /**
     * @dev 添加流动性
     * @param amountA TokenA 数量
     * @param amountB TokenB 数量
     * @return liquidityMinted 获得的流动性份额
     * 
     * 首次添加：liquidity = sqrt(amountA * amountB)
     * 后续添加：按比例添加
     */
    function addLiquidity(
        uint256 amountA,
        uint256 amountB
    ) external returns (uint256 liquidityMinted) {
        if (amountA == 0 || amountB == 0) revert InsufficientInputAmount();
        
        // 转账代币到合约
        tokenA.safeTransferFrom(msg.sender, address(this), amountA);
        tokenB.safeTransferFrom(msg.sender, address(this), amountB);
        
        if (totalLiquidity == 0) {
            // 首次添加流动性
            liquidityMinted = sqrt(amountA * amountB);
        } else {
            // 按现有比例添加
            uint256 liquidityA = (amountA * totalLiquidity) / reserveA;
            uint256 liquidityB = (amountB * totalLiquidity) / reserveB;
            
            // 取较小值，保持比例
            liquidityMinted = liquidityA < liquidityB ? liquidityA : liquidityB;
        }
        
        if (liquidityMinted == 0) revert InsufficientLiquidity();
        
        // 更新状态
        liquidity[msg.sender] += liquidityMinted;
        totalLiquidity += liquidityMinted;
        
        _updateReserves();
        
        emit LiquidityAdded(msg.sender, amountA, amountB, liquidityMinted);
    }
    
    /**
     * @dev 移除流动性
     * @param liquidityAmount 要移除的流动性份额
     * @return amountA 获得的 TokenA
     * @return amountB 获得的 TokenB
     */
    function removeLiquidity(
        uint256 liquidityAmount
    ) external returns (uint256 amountA, uint256 amountB) {
        if (liquidityAmount == 0) revert InsufficientInputAmount();
        if (liquidity[msg.sender] < liquidityAmount) revert InsufficientLiquidity();
        
        // 计算应得的代币
        amountA = (liquidityAmount * reserveA) / totalLiquidity;
        amountB = (liquidityAmount * reserveB) / totalLiquidity;
        
        // 更新状态
        liquidity[msg.sender] -= liquidityAmount;
        totalLiquidity -= liquidityAmount;
        
        // 转账代币
        tokenA.safeTransfer(msg.sender, amountA);
        tokenB.safeTransfer(msg.sender, amountB);
        
        _updateReserves();
        
        emit LiquidityRemoved(msg.sender, amountA, amountB, liquidityAmount);
    }
    
    // ============ 交换功能 ============
    
    /**
     * @dev 交换代币
     * @param tokenIn 输入代币地址
     * @param amountIn 输入数量
     * @param minAmountOut 最小输出数量（滑点保护）
     * @return amountOut 实际输出数量
     * 
     * 恒定乘积公式：
     * (reserveIn + amountInWithFee) * (reserveOut - amountOut) = reserveIn * reserveOut
     */
    function swap(
        address tokenIn,
        uint256 amountIn,
        uint256 minAmountOut
    ) external returns (uint256 amountOut) {
        if (amountIn == 0) revert InsufficientInputAmount();
        if (tokenIn != address(tokenA) && tokenIn != address(tokenB)) {
            revert InvalidToken();
        }
        
        bool isAToB = tokenIn == address(tokenA);
        
        IERC20 inputToken = isAToB ? tokenA : tokenB;
        IERC20 outputToken = isAToB ? tokenB : tokenA;
        
        uint256 reserveIn = isAToB ? reserveA : reserveB;
        uint256 reserveOut = isAToB ? reserveB : reserveA;
        
        // 转账输入代币
        inputToken.safeTransferFrom(msg.sender, address(this), amountIn);
        
        // 计算输出数量（扣除手续费）
        amountOut = getAmountOut(amountIn, reserveIn, reserveOut);
        
        if (amountOut < minAmountOut) revert InsufficientOutputAmount();
        if (amountOut >= reserveOut) revert InsufficientLiquidity();
        
        // 转账输出代币
        outputToken.safeTransfer(msg.sender, amountOut);
        
        _updateReserves();
        
        emit TokenSwapped(
            msg.sender,
            tokenIn,
            amountIn,
            address(outputToken),
            amountOut
        );
    }
    
    /**
     * @dev 计算输出数量
     * @param amountIn 输入数量
     * @param reserveIn 输入代币储备
     * @param reserveOut 输出代币储备
     * @return amountOut 输出数量
     * 
     * 公式：
     * amountInWithFee = amountIn * (10000 - 30) / 10000 = amountIn * 9970 / 10000
     * amountOut = (amountInWithFee * reserveOut) / (reserveIn + amountInWithFee)
     */
    function getAmountOut(
        uint256 amountIn,
        uint256 reserveIn,
        uint256 reserveOut
    ) public pure returns (uint256 amountOut) {
        if (amountIn == 0) revert InsufficientInputAmount();
        if (reserveIn == 0 || reserveOut == 0) revert InsufficientLiquidity();
        
        uint256 amountInWithFee = amountIn * (FEE_DENOMINATOR - FEE);
        uint256 numerator = amountInWithFee * reserveOut;
        uint256 denominator = (reserveIn * FEE_DENOMINATOR) + amountInWithFee;
        
        amountOut = numerator / denominator;
    }
    
    /**
     * @dev 计算输入数量
     * @param amountOut 期望输出数量
     * @param reserveIn 输入代币储备
     * @param reserveOut 输出代币储备
     * @return amountIn 需要的输入数量
     */
    function getAmountIn(
        uint256 amountOut,
        uint256 reserveIn,
        uint256 reserveOut
    ) public pure returns (uint256 amountIn) {
        if (amountOut == 0) revert InsufficientOutputAmount();
        if (amountOut >= reserveOut) revert InsufficientLiquidity();
        
        uint256 numerator = reserveIn * amountOut * FEE_DENOMINATOR;
        uint256 denominator = (reserveOut - amountOut) * (FEE_DENOMINATOR - FEE);
        
        amountIn = (numerator / denominator) + 1;
    }
    
    // ============ 查询功能 ============
    
    /**
     * @dev 获取当前汇率
     * @return priceA 1 个 TokenA 等于多少 TokenB
     * @return priceB 1 个 TokenB 等于多少 TokenA
     */
    function getPrice() external view returns (uint256 priceA, uint256 priceB) {
        if (reserveA == 0 || reserveB == 0) return (0, 0);
        
        // 价格 = reserveOut / reserveIn（考虑精度）
        priceA = (reserveB * 1e18) / reserveA;
        priceB = (reserveA * 1e18) / reserveB;
    }
    
    /**
     * @dev 计算添加流动性需要的配对数量
     * @param amountA 提供的 TokenA 数量
     * @return amountB 需要的 TokenB 数量
     */
    function quote(
        uint256 amountA
    ) external view returns (uint256 amountB) {
        if (reserveA == 0 || reserveB == 0) revert InsufficientLiquidity();
        amountB = (amountA * reserveB) / reserveA;
    }
    
    /**
     * @dev 获取流动性池信息
     */
    function getPoolInfo() external view returns (
        uint256 reserveA_,
        uint256 reserveB_,
        uint256 totalLiquidity_,
        uint256 priceA,
        uint256 priceB
    ) {
        (priceA, priceB) = this.getPrice();
        return (reserveA, reserveB, totalLiquidity, priceA, priceB);
    }
    
    /**
     * @dev 获取用户的流动性份额价值
     */
    function getLiquidityValue(
        address user
    ) external view returns (uint256 amountA, uint256 amountB) {
        uint256 userLiquidity = liquidity[user];
        if (userLiquidity == 0 || totalLiquidity == 0) return (0, 0);
        
        amountA = (userLiquidity * reserveA) / totalLiquidity;
        amountB = (userLiquidity * reserveB) / totalLiquidity;
    }
    
    // ============ 内部函数 ============
    
    /**
     * @dev 更新储备量
     */
    function _updateReserves() internal {
        reserveA = tokenA.balanceOf(address(this));
        reserveB = tokenB.balanceOf(address(this));
        emit Sync(reserveA, reserveB);
    }
    
    /**
     * @dev 平方根计算（ Babylonian 方法）
     */
    function sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }
}
