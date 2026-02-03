// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title Proxy
 * @dev 代理合约 - 学习可升级合约（代理模式）
 * 
 * 代理模式原理：
 * - 代理合约存储状态
 * - 逻辑合约存储代码
 * - delegatecall 在代理上下文中执行逻辑合约代码
 * 
 * 升级时只需更换逻辑合约地址
 */
contract Proxy {
    
    // 逻辑合约地址（存储在特定 slot，避免冲突）
    bytes32 private constant IMPLEMENTATION_SLOT = 
        bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1);
    
    // 管理员地址
    bytes32 private constant ADMIN_SLOT = 
        bytes32(uint256(keccak256('eip1967.proxy.admin')) - 1);
    
    // 事件
    event Upgraded(address indexed implementation);
    event AdminChanged(address indexed previousAdmin, address indexed newAdmin);
    
    // 错误
    error NotAdmin();
    error ImplementationNotContract();
    error DelegateCallFailed();
    
    constructor(address _implementation) {
        _setAdmin(msg.sender);
        _setImplementation(_implementation);
    }
    
    /**
     * @dev fallback 函数，将所有调用委托给逻辑合约
     */
    fallback() external payable {
        _delegate(_getImplementation());
    }
    
    receive() external payable {
        _delegate(_getImplementation());
    }
    
    /**
     * @dev delegatecall 实现
     */
    function _delegate(address _implementation) internal {
        assembly {
            // 复制 msg.data
            calldatacopy(0, 0, calldatasize())
            
            // 执行 delegatecall
            let result := delegatecall(gas(), _implementation, 0, calldatasize(), 0, 0)
            
            // 复制返回数据
            returndatacopy(0, 0, returndatasize())
            
            // 根据结果返回或 revert
            switch result
            case 0 {
                revert(0, returndatasize())
            }
            default {
                return(0, returndatasize())
            }
        }
    }
    
    // ============ 管理员功能 ============
    
    /**
     * @dev 升级逻辑合约
     */
    function upgradeTo(address _newImplementation) external {
        if (msg.sender != _getAdmin()) revert NotAdmin();
        _setImplementation(_newImplementation);
        emit Upgraded(_newImplementation);
    }
    
    /**
     * @dev 转移管理员权限
     */
    function changeAdmin(address _newAdmin) external {
        if (msg.sender != _getAdmin()) revert NotAdmin();
        emit AdminChanged(_getAdmin(), _newAdmin);
        _setAdmin(_newAdmin);
    }
    
    /**
     * @dev 获取逻辑合约地址
     */
    function implementation() external view returns (address) {
        return _getImplementation();
    }
    
    /**
     * @dev 获取管理员地址
     */
    function admin() external view returns (address) {
        return _getAdmin();
    }
    
    // ============ 内部函数 ============
    
    function _getImplementation() internal view returns (address impl) {
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            impl := sload(slot)
        }
    }
    
    function _setImplementation(address _implementation) internal {
        if (_implementation.code.length == 0) revert ImplementationNotContract();
        
        bytes32 slot = IMPLEMENTATION_SLOT;
        assembly {
            sstore(slot, _implementation)
        }
    }
    
    function _getAdmin() internal view returns (address adm) {
        bytes32 slot = ADMIN_SLOT;
        assembly {
            adm := sload(slot)
        }
    }
    
    function _setAdmin(address _admin) internal {
        bytes32 slot = ADMIN_SLOT;
        assembly {
            sstore(slot, _admin)
        }
    }
}

/**
 * @title LogicV1
 * @dev 逻辑合约 V1
 */
contract LogicV1 {
    
    // 注意：变量布局必须与代理合约一致
    // 代理合约使用了前两个 slot，所以从 slot 2 开始
    
    uint256 public value;
    address public owner;
    
    event ValueChanged(uint256 newValue);
    event Initialized(address owner);
    
    function initialize(address _owner) external {
        require(owner == address(0), "Already initialized");
        owner = _owner;
        emit Initialized(_owner);
    }
    
    function setValue(uint256 _value) external {
        require(msg.sender == owner, "Not owner");
        value = _value;
        emit ValueChanged(_value);
    }
    
    function getValue() external view returns (uint256) {
        return value;
    }
    
    function version() external pure returns (string memory) {
        return "1.0.0";
    }
}

/**
 * @title LogicV2
 * @dev 逻辑合约 V2 - 添加新功能
 */
contract LogicV2 {
    
    uint256 public value;
    address public owner;
    
    // 新增状态变量
    uint256 public multiplier;
    
    event ValueChanged(uint256 newValue);
    event MultiplierChanged(uint256 newMultiplier);
    
    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }
    
    function setValue(uint256 _value) external onlyOwner {
        value = _value;
        emit ValueChanged(_value);
    }
    
    // 新增功能
    function setMultiplier(uint256 _multiplier) external onlyOwner {
        multiplier = _multiplier;
        emit MultiplierChanged(_multiplier);
    }
    
    function getComputedValue() external view returns (uint256) {
        return value * multiplier;
    }
    
    function version() external pure returns (string memory) {
        return "2.0.0";
    }
}
