# 智能合约安全审计检查清单

> 部署前必须检查的项目

## 🔴 高危漏洞

### 1. 重入攻击
- [ ] 使用 Checks-Effects-Interactions 模式
- [ ] 或使用 ReentrancyGuard
- [ ] 避免在转账后修改状态

### 2. 访问控制
- [ ] 所有敏感函数有权限检查
- [ ] 使用 OpenZeppelin Ownable/AccessControl
- [ ] 不使用 tx.origin

### 3. 整数溢出
- [ ] Solidity 0.8+ 自动检查
- [ ] 或使用 SafeMath (0.8 之前)

### 4. 未检查的外部调用
- [ ] 检查 call/send/transfer 返回值
- [ ] 使用 Address.sendValue (OpenZeppelin)

## 🟡 中危漏洞

### 5. 前端运行
- [ ] 添加滑点保护 (minAmountOut)
- [ ] 使用 commit-reveal 模式（关键操作）

### 6. 时间戳依赖
- [ ] 不用于关键随机数
- [ ] 可以接受 ±15 秒误差

### 7. DoS
- [ ] 使用 Pull over Push 模式
- [ ] 避免无界循环

### 8. 随机数可预测
- [ ] 不使用 block 数据生成随机数
- [ ] 使用 Chainlink VRF

## 🟢 低危/最佳实践

### 9. 代码质量
- [ ] 事件记录所有状态变化
- [ ] 自定义错误代替 require 字符串
- [ ] 函数可见性明确 (public/external)

### 10. Gas 优化
- [ ] 变量打包
- [ ] 使用 calldata
- [ ] 短路优化

### 11. 紧急机制
- [ ] 可暂停功能 (Pausable)
- [ ] 紧急提款/逃生舱

### 12. 测试覆盖
- [ ] 单元测试 > 90%
- [ ] 集成测试
- [ ] 模糊测试 (可选)

## 📋 部署前检查

- [ ] 在测试网充分测试
- [ ] 通过 Slither/Mythril 静态分析
- [ ] 多签或 Timelock 控制关键函数
- [ ] 设置监控和告警
- [ ] 准备应急响应计划

## 🔧 工具推荐

```bash
# 静态分析
slither .
myth analyze contracts/MyContract.sol

# 测试
hardhat test
hardhat coverage

# 形式化验证（高级）
# Certora, Manticore
```

---
*安全无小事，谨慎再谨慎*
