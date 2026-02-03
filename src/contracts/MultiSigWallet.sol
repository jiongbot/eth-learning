// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title MultiSigWallet
 * @dev 多签钱包合约 - 学习多重签名安全机制
 * 
 * 学习要点：
 * - 多签机制（m-of-n）
 * - 交易生命周期（提交 → 确认 → 执行）
 * - 权限管理（添加/移除签名者）
 * - 重入攻击防护
 * 
 * 使用场景：
 * - 团队资金管理
 * - 项目方国库
 * - 去中心化组织财库
 */
contract MultiSigWallet {
    
    // ============ 事件 ============
    
    event Deposit(address indexed sender, uint256 amount, uint256 balance);
    event TransactionSubmitted(
        uint256 indexed txId,
        address indexed to,
        uint256 value,
        bytes data
    );
    event TransactionConfirmed(uint256 indexed txId, address indexed owner);
    event TransactionRevoked(uint256 indexed txId, address indexed owner);
    event TransactionExecuted(uint256 indexed txId);
    event TransactionFailed(uint256 indexed txId, string reason);
    event OwnerAdded(address indexed owner);
    event OwnerRemoved(address indexed owner);
    event RequirementChanged(uint256 required);
    
    // ============ 状态变量 ============
    
    // 交易结构体
    struct Transaction {
        address to;           // 目标地址
        uint256 value;        // ETH 金额
        bytes data;           // 调用数据
        bool executed;        // 是否已执行
        uint256 confirmations; // 确认数量
    }
    
    // 签名者列表
    address[] public owners;
    
    // 是否为签名者
    mapping(address => bool) public isOwner;
    
    // 需要的确认数（m-of-n 中的 m）
    uint256 public required;
    
    // 交易列表
    Transaction[] public transactions;
    
    // 交易确认状态：txId => owner => 是否确认
    mapping(uint256 => mapping(address => bool)) public isConfirmed;
    
    // ============ 修饰符 ============
    
    modifier onlyOwner() {
        require(isOwner[msg.sender], "Not owner");
        _;
    }
    
    modifier txExists(uint256 _txId) {
        require(_txId < transactions.length, "Transaction does not exist");
        _;
    }
    
    modifier notExecuted(uint256 _txId) {
        require(!transactions[_txId].executed, "Transaction already executed");
        _;
    }
    
    modifier notConfirmed(uint256 _txId) {
        require(!isConfirmed[_txId][msg.sender], "Transaction already confirmed");
        _;
    }
    
    // ============ 构造函数 ============
    
    /**
     * @dev 构造函数
     * @param _owners 初始签名者地址数组
     * @param _required 需要的确认数
     * 
     * 要求：
     * - 至少一个签名者
     * - 需要的确认数 <= 签名者数量
     * - 需要的确认数 > 0
     * - 签名者地址不能为零地址
     * - 签名者不能重复
     */
    constructor(address[] memory _owners, uint256 _required) {
        require(_owners.length > 0, "Owners required");
        require(
            _required > 0 && _required <= _owners.length,
            "Invalid required number"
        );
        
        for (uint256 i = 0; i < _owners.length; i++) {
            address owner = _owners[i];
            
            require(owner != address(0), "Invalid owner");
            require(!isOwner[owner], "Owner not unique");
            
            isOwner[owner] = true;
            owners.push(owner);
        }
        
        required = _required;
    }
    
    // ============ 接收 ETH ============
    
    /**
     * @dev 接收 ETH 转账
     */
    receive() external payable {
        emit Deposit(msg.sender, msg.value, address(this).balance);
    }
    
    fallback() external payable {
        emit Deposit(msg.sender, msg.value, address(this).balance);
    }
    
    // ============ 交易管理 ============
    
    /**
     * @dev 提交新交易
     * @param _to 目标地址
     * @param _value ETH 金额
     * @param _data 调用数据
     * @return txId 交易 ID
     */
    function submitTransaction(
        address _to,
        uint256 _value,
        bytes memory _data
    ) public onlyOwner returns (uint256 txId) {
        txId = transactions.length;
        
        transactions.push(Transaction({
            to: _to,
            value: _value,
            data: _data,
            executed: false,
            confirmations: 0
        }));
        
        emit TransactionSubmitted(txId, _to, _value, _data);
    }
    
    /**
     * @dev 确认交易
     * @param _txId 交易 ID
     */
    function confirmTransaction(
        uint256 _txId
    ) public onlyOwner txExists(_txId) notExecuted(_txId) notConfirmed(_txId) {
        Transaction storage transaction = transactions[_txId];
        transaction.confirmations++;
        isConfirmed[_txId][msg.sender] = true;
        
        emit TransactionConfirmed(_txId, msg.sender);
    }
    
    /**
     * @dev 撤销确认
     * @param _txId 交易 ID
     */
    function revokeConfirmation(
        uint256 _txId
    ) public onlyOwner txExists(_txId) notExecuted(_txId) {
        require(isConfirmed[_txId][msg.sender], "Transaction not confirmed");
        
        Transaction storage transaction = transactions[_txId];
        transaction.confirmations--;
        isConfirmed[_txId][msg.sender] = false;
        
        emit TransactionRevoked(_txId, msg.sender);
    }
    
    /**
     * @dev 执行交易
     * @param _txId 交易 ID
     * 
     * 安全考虑：
     * - 检查确认数是否达标
     * - 防止重入攻击（先标记 executed）
     * - 使用 call 而不是 transfer/send
     */
    function executeTransaction(
        uint256 _txId
    ) public onlyOwner txExists(_txId) notExecuted(_txId) {
        Transaction storage transaction = transactions[_txId];
        
        require(
            transaction.confirmations >= required,
            "Not enough confirmations"
        );
        require(
            address(this).balance >= transaction.value,
            "Insufficient balance"
        );
        
        // 先标记为已执行，防止重入
        transaction.executed = true;
        
        // 执行调用
        (bool success, ) = transaction.to.call{value: transaction.value}(
            transaction.data
        );
        
        if (success) {
            emit TransactionExecuted(_txId);
        } else {
            // 如果失败，恢复状态
            transaction.executed = false;
            emit TransactionFailed(_txId, "Execution failed");
            revert("Transaction execution failed");
        }
    }
    
    /**
     * @dev 一键提交并确认交易
     */
    function submitAndConfirm(
        address _to,
        uint256 _value,
        bytes memory _data
    ) external onlyOwner returns (uint256 txId) {
        txId = submitTransaction(_to, _value, _data);
        confirmTransaction(txId);
    }
    
    // ============ 批量操作 ============
    
    /**
     * @dev 批量确认多个交易
     */
    function confirmMultiple(uint256[] calldata _txIds) external onlyOwner {
        for (uint256 i = 0; i < _txIds.length; i++) {
            if (
                _txIds[i] < transactions.length &&
                !transactions[_txIds[i]].executed &&
                !isConfirmed[_txIds[i]][msg.sender]
            ) {
                confirmTransaction(_txIds[i]);
            }
        }
    }
    
    // ============ 查询功能 ============
    
    /**
     * @dev 获取交易数量
     */
    function getTransactionCount() external view returns (uint256) {
        return transactions.length;
    }
    
    /**
     * @dev 获取交易详情
     */
    function getTransaction(
        uint256 _txId
    ) external view returns (
        address to,
        uint256 value,
        bytes memory data,
        bool executed,
        uint256 confirmations
    ) {
        Transaction storage t = transactions[_txId];
        return (t.to, t.value, t.data, t.executed, t.confirmations);
    }
    
    /**
     * @dev 获取所有签名者
     */
    function getOwners() external view returns (address[] memory) {
        return owners;
    }
    
    /**
     * @dev 检查交易是否可执行
     */
    function isExecutable(uint256 _txId) external view returns (bool) {
        if (_txId >= transactions.length) return false;
        Transaction storage t = transactions[_txId];
        return !t.executed && t.confirmations >= required;
    }
    
    /**
     * @dev 获取钱包余额
     */
    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
