// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title FlashLoan
 * @dev 闪电贷合约 - 学习闪电贷原理
 * 
 * 闪电贷规则：
 * - 在同一交易中借出和归还
 * - 无需抵押
 * - 收取少量手续费（通常 0.09%）
 * 
 * 使用场景：
 * - 套利
 * - 清算
 * - 抵押品互换
 */
contract FlashLoan {
    
    // 手续费（基点，9 = 0.09%）
    uint256 public constant FEE = 9;
    uint256 public constant FEE_DENOMINATOR = 10000;
    
    // 事件
    event FlashLoan(address indexed borrower, uint256 amount, uint256 fee);
    
    // 错误
    error RepayFailed();
    error InsufficientBalance();
    error CallbackFailed();
    
    /**
     * @dev 执行闪电贷
     * @param amount 借款金额
     * @param data 传递给接收者的数据
     */
    function flashLoan(uint256 amount, bytes calldata data) external {
        uint256 fee = (amount * FEE) / FEE_DENOMINATOR;
        uint256 balanceBefore = address(this).balance;
        
        if (balanceBefore < amount) revert InsufficientBalance();
        
        // 转账给借款者
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        if (!success) revert CallbackFailed();
        
        // 调用借款者的回调函数
        IFlashLoanReceiver(msg.sender).executeOperation(amount, fee, data);
        
        // 检查是否归还（本金 + 手续费）
        uint256 balanceAfter = address(this).balance;
        if (balanceAfter < balanceBefore + fee) {
            revert RepayFailed();
        }
        
        emit FlashLoan(msg.sender, amount, fee);
    }
    
    /**
     * @dev 获取单笔闪电贷费用
     */
    function getFlashLoanFee(uint256 amount) external pure returns (uint256) {
        return (amount * FEE) / FEE_DENOMINATOR;
    }
    
    receive() external payable {}
}

/**
 * @title IFlashLoanReceiver
 * @dev 闪电贷接收者接口
 */
interface IFlashLoanReceiver {
    function executeOperation(
        uint256 amount,
        uint256 fee,
        bytes calldata data
    ) external payable;
}

/**
 * @title FlashLoanArbitrage
 * @dev 闪电贷套利示例
 * 
 * 套利流程：
 * 1. 借出闪电贷
 * 2. 在 DEX A 低价买入
 * 3. 在 DEX B 高价卖出
 * 4. 归还闪电贷 + 手续费
 * 5. 保留利润
 */
contract FlashLoanArbitrage is IFlashLoanReceiver {
    
    address public owner;
    address public flashLoanProvider;
    
    // 模拟 DEX 价格
    uint256 public dexABuyPrice = 1000;  // 1 ETH = 1000 Token
    uint256 public dexASellPrice = 990;
    uint256 public dexBBuyPrice = 1010;
    uint256 public dexBSellPrice = 1000;
    
    event ArbitrageExecuted(uint256 profit);
    
    constructor(address _flashLoanProvider) {
        owner = msg.sender;
        flashLoanProvider = _flashLoanProvider;
    }
    
    /**
     * @dev 发起套利
     */
    function executeArbitrage(uint256 loanAmount) external {
        require(msg.sender == owner, "Not owner");
        
        // 编码套利参数
        bytes memory data = abi.encode("arbitrage");
        
        // 调用闪电贷
        FlashLoan(flashLoanProvider).flashLoan(loanAmount, data);
    }
    
    /**
     * @dev 闪电贷回调函数
     */
    function executeOperation(
        uint256 amount,
        uint256 fee,
        bytes calldata /* data */
    ) external payable override {
        require(msg.sender == flashLoanProvider, "Invalid caller");
        
        // 模拟套利操作
        // 1. 用 ETH 在 DEX A 买 Token
        uint256 tokensBought = (amount * dexABuyPrice) / 1000;
        
        // 2. 在 DEX B 卖出 Token 获得 ETH
        uint256 ethReceived = (tokensBought * 1000) / dexBSellPrice;
        
        // 计算利润
        uint256 totalRepay = amount + fee;
        require(ethReceived > totalRepay, "Not profitable");
        
        uint256 profit = ethReceived - totalRepay;
        
        // 归还闪电贷
        (bool success, ) = payable(flashLoanProvider).call{value: totalRepay}("");
        require(success, "Repay failed");
        
        emit ArbitrageExecuted(profit);
    }
    
    /**
     * @dev 提取利润
     */
    function withdraw() external {
        require(msg.sender == owner, "Not owner");
        payable(owner).transfer(address(this).balance);
    }
    
    receive() external payable {}
}
