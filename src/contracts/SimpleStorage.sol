// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title SimpleStorage
 * @dev 以太坊学习的第一个合约 - 基础存储示例
 * 
 * 学习要点：
 * - 状态变量（存储在链上）
 * - 函数修饰符（view/pure）
 * - 事件（链上日志）
 * - 访问控制（onlyOwner）
 */
contract SimpleStorage {
    // 状态变量 - 永久存储在区块链上
    uint256 private storedValue;
    address public owner;
    
    // 事件 - 用于记录状态变化，前端可监听
    event ValueChanged(uint256 oldValue, uint256 newValue, address changedBy);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    
    // 错误定义 - Solidity 0.8+ 推荐方式，比 require 更省 gas
    error NotOwner(address caller);
    error InvalidValue(uint256 provided, string reason);
    
    /**
     * @dev 构造函数 - 部署时执行一次
     * msg.sender 是部署者地址
     */
    constructor() {
        owner = msg.sender;
        storedValue = 0;
    }
    
    /**
     * @dev 修饰符 - 限制只有合约所有者能调用
     * _ 表示函数体插入的位置
     */
    modifier onlyOwner() {
        if (msg.sender != owner) {
            revert NotOwner(msg.sender);
        }
        _;
    }
    
    /**
     * @dev 存储一个新值
     * @param _value 要存储的无符号整数
     * 
     * 注意：
     * - 需要交易（消耗 gas）
     * - 会修改链上状态
     */
    function set(uint256 _value) public onlyOwner {
        // 业务逻辑验证
        if (_value == type(uint256).max) {
            revert InvalidValue(_value, "Value cannot be max uint256");
        }
        
        uint256 oldValue = storedValue;
        storedValue = _value;
        
        // 触发事件，通知前端
        emit ValueChanged(oldValue, _value, msg.sender);
    }
    
    /**
     * @dev 读取存储的值
     * @return 当前存储的值
     * 
     * 注意：
     * - view 修饰符表示不修改状态
     * - 免费调用（不消耗 gas）
     */
    function get() public view returns (uint256) {
        return storedValue;
    }
    
    /**
     * @dev 批量增加数值
     * @param _increment 要增加的值
     * @return 增加后的新值
     * 
     * 学习点：函数返回值
     */
    function increment(uint256 _increment) public onlyOwner returns (uint256) {
        // 检查溢出（Solidity 0.8+ 自动检查，但显式表达更清晰）
        if (storedValue > type(uint256).max - _increment) {
            revert InvalidValue(_increment, "Increment would overflow");
        }
        
        uint256 oldValue = storedValue;
        storedValue += _increment;
        
        emit ValueChanged(oldValue, storedValue, msg.sender);
        return storedValue;
    }
    
    /**
     * @dev 转移合约所有权
     * @param _newOwner 新所有者地址
     * 
     * 安全要点：
     * - 验证新地址不为零地址
     * - 使用事件记录所有权变更
     */
    function transferOwnership(address _newOwner) public onlyOwner {
        if (_newOwner == address(0)) {
            revert InvalidValue(0, "New owner cannot be zero address");
        }
        
        address oldOwner = owner;
        owner = _newOwner;
        
        emit OwnershipTransferred(oldOwner, _newOwner);
    }
    
    /**
     * @dev 获取合约基本信息
     * @return value 当前值
     * @return contractOwner 合约所有者
     * @return contractAddress 合约地址
     * 
     * 学习点：返回多个值
     */
    function getInfo() public view returns (
        uint256 value,
        address contractOwner,
        address contractAddress
    ) {
        return (storedValue, owner, address(this));
    }
}
