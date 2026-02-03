// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title Counter
 * @dev 计数器合约 - 学习基础状态管理
 * 
 * 学习要点：
 * - 简单的递增/递减逻辑
 * - 计数器模式（OpenZeppelin 也有类似实现）
 */
contract Counter {
    uint256 private count;
    
    event CountChanged(uint256 newCount, string operation);
    
    error CounterUnderflow(uint256 current, uint256 decrement);
    
    /**
     * @dev 获取当前计数
     */
    function getCount() public view returns (uint256) {
        return count;
    }
    
    /**
     * @dev 递增计数器
     */
    function increment() public {
        count += 1;
        emit CountChanged(count, "increment");
    }
    
    /**
     * @dev 递减计数器（带下溢检查）
     */
    function decrement() public {
        if (count == 0) {
            revert CounterUnderflow(count, 1);
        }
        count -= 1;
        emit CountChanged(count, "decrement");
    }
    
    /**
     * @dev 批量递增
     * @param _amount 增加的数量
     */
    function incrementBy(uint256 _amount) public {
        count += _amount;
        emit CountChanged(count, "incrementBy");
    }
    
    /**
     * @dev 重置计数器
     */
    function reset() public {
        count = 0;
        emit CountChanged(count, "reset");
    }
}
