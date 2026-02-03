# 03 - 智能合约安全

## 常见漏洞清单

### 1. 重入攻击（Reentrancy）

**原理：** 外部调用在状态更新前发生，攻击者递归调用。

```solidity
// ❌ 漏洞代码
function withdraw() public {
    uint256 amount = balances[msg.sender];
    require(amount > 0);
    
    // 先转账（危险！）
    (bool success, ) = msg.sender.call{value: amount}("");
    require(success);
    
    // 后更新状态
    balances[msg.sender] = 0;
}
```

**攻击流程：**
```
1. 攻击者部署恶意合约
2. 调用 withdraw()
3. 收到 ETH 时触发 receive()
4. receive() 再次调用 withdraw()
5. 余额还没更新，可以重复提取
6. 直到合约被掏空
```

**修复方案：**
```solidity
// ✅ 方案 1：Checks-Effects-Interactions 模式
function withdraw() public {
    uint256 amount = balances[msg.sender];
    require(amount > 0, "No balance");
    
    // 1. Checks（上面已完成）
    // 2. Effects（先更新状态）
    balances[msg.sender] = 0;
    
    // 3. Interactions（最后外部调用）
    (bool success, ) = msg.sender.call{value: amount}("");
    require(success, "Transfer failed");
}

// ✅ 方案 2：重入锁（OpenZeppelin）
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract SafeContract is ReentrancyGuard {
    function withdraw() public nonReentrant {
        // 自动防止重入
    }
}

// ✅ 方案 3：使用 transfer/send（限制 gas）
function withdraw() public {
    uint256 amount = balances[msg.sender];
    balances[msg.sender] = 0;
    
    payable(msg.sender).transfer(amount);  // 仅 2300 gas
}
```

### 2. 整数溢出/下溢

**历史：** Solidity < 0.8 需要 SafeMath，0.8+ 自动检查。

```solidity
// Solidity 0.7.x 漏洞
function add(uint256 a, uint256 b) public pure returns (uint256) {
    return a + b;  // 可能溢出
}

// ✅ Solidity 0.8+ 自动回滚
function add(uint256 a, uint256 b) public pure returns (uint256) {
    return a + b;  // 溢出时自动 revert
}

// 如需显式允许溢出（罕见）
function uncheckedAdd(uint256 a, uint256 b) public pure returns (uint256) {
    unchecked {
        return a + b;  // 不检查溢出
    }
}
```

### 3. 访问控制缺失

```solidity
// ❌ 漏洞：任何人都可以调用
function changeOwner(address newOwner) public {
    owner = newOwner;
}

// ✅ 修复
function changeOwner(address newOwner) public {
    require(msg.sender == owner, "Not owner");
    require(newOwner != address(0), "Invalid address");
    owner = newOwner;
}

// ✅ 更好的方式：使用 OpenZeppelin
import "@openzeppelin/contracts/access/Ownable.sol";

contract MyContract is Ownable {
    function changeOwner(address newOwner) public onlyOwner {
        transferOwnership(newOwner);
    }
}
```

### 4. 可预测随机数

```solidity
// ❌ 漏洞：区块数据可被操控
function random() public view returns (uint256) {
    return uint256(keccak256(abi.encodePacked(
        block.timestamp,
        block.number,
        msg.sender
    ))) % 100;
}

// ✅ 修复方案 1：Chainlink VRF（可验证随机函数）
import "@chainlink/contracts/src/v0.8/VRFConsumerBase.sol";

contract RandomNumber is VRFConsumerBase {
    function getRandomNumber() public returns (bytes32 requestId) {
        return requestRandomness(keyHash, fee);
    }
    
    function fulfillRandomness(bytes32 requestId, uint256 randomness) internal override {
        // 使用 randomness
    }
}

// ✅ 修复方案 2：Commit-Reveal 模式
mapping(address => bytes32) public commitments;
mapping(address => uint256) public revealedNumbers;

function commit(bytes32 hash) public {
    commitments[msg.sender] = hash;
}

function reveal(uint256 number, bytes32 secret) public {
    require(commitments[msg.sender] == keccak256(abi.encodePacked(number, secret)));
    revealedNumbers[msg.sender] = number;
}
```

### 5. 前端运行（Front-running）

**原理：** 矿工/套利者看到你的交易后，以更高 gas 价格抢先执行。

**场景：**
```solidity
// 套利场景
function buyToken(uint256 maxPrice) public {
    // 如果市场价格 < maxPrice，购买
}
// 攻击者看到你的 maxPrice = 100，抢先以 90 买入，再以 100 卖给你
```

**修复方案：**
```solidity
// ✅ 方案 1：限制滑点
function swap(uint256 amountIn, uint256 minAmountOut) public {
    uint256 amountOut = getAmountOut(amountIn);
    require(amountOut >= minAmountOut, "Slippage exceeded");
    // 执行交换
}

// ✅ 方案 2：提交-揭示模式（大额交易）
// ✅ 方案 3：使用 Flashbots（私有交易池）
```

### 6. 拒绝服务（DoS）

```solidity
// ❌ 漏洞：push 模式支付
function distribute() public {
    for (uint i = 0; i < recipients.length; i++) {
        // 如果 recipients[i] 是恶意合约，会 revert
        recipients[i].transfer(amount);
    }
}

// ✅ 修复：Pull over Push 模式
mapping(address => uint256) public pendingWithdrawals;

function distribute() public {
    for (uint i = 0; i < recipients.length; i++) {
        pendingWithdrawals[recipients[i]] += amount;
    }
}

function withdraw() public {
    uint256 amount = pendingWithdrawals[msg.sender];
    pendingWithdrawals[msg.sender] = 0;
    payable(msg.sender).transfer(amount);
}
```

### 7. 时间戳依赖

```solidity
// ❌ 漏洞：矿工可操控（±15 秒）
function isWinner() public view returns (bool) {
    return block.timestamp % 2 == 0;
}

// ✅ 修复：仅用于非关键时间判断
function canWithdraw() public view returns (bool) {
    // 用于大致的时间判断，不影响核心逻辑
    return block.timestamp > unlockTime;
}
```

### 8. tx.origin 钓鱼

```solidity
// ❌ 漏洞：永远不要使用 tx.origin
function transferOwnership(address newOwner) public {
    require(tx.origin == owner);  // 危险！
    owner = newOwner;
}

// 攻击合约
contract Attack {
    function attack() public {
        // 诱骗用户调用此函数
        // tx.origin = 用户，msg.sender = Attack 合约
        victim.transferOwnership(attacker);
    }
}

// ✅ 修复：始终使用 msg.sender
function transferOwnership(address newOwner) public {
    require(msg.sender == owner, "Not owner");
    owner = newOwner;
}
```

### 9. 未检查的外部调用返回值

```solidity
// ❌ 漏洞：忽略返回值
function sendEther(address to) public {
    to.call{value: 1 ether}("");  // 失败也不报错
}

// ✅ 修复：检查返回值
function sendEther(address to) public {
    (bool success, ) = to.call{value: 1 ether}("");
    require(success, "Transfer failed");
}

// 或使用更安全的 transfer
function sendEther(address to) public {
    payable(to).transfer(1 ether);  // 失败自动 revert
}
```

### 10.  delegatecall 风险

```solidity
// 风险：delegatecall 在调用者上下文中执行代码
// 可能导致存储槽冲突、selfdestruct

// ✅ 仅用于代理模式，且需专业审计
contract Proxy {
    address public implementation;
    
    fallback() external payable {
        address impl = implementation;
        assembly {
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }
}
```

## 安全最佳实践

### 开发阶段

1. **使用已审计的库**
   - OpenZeppelin Contracts
   - Solmate

2. **静态分析工具**
   ```bash
   # Slither
   pip install slither-analyzer
   slither .
   
   # Mythril
   pip install mythril
   myth analyze contracts/MyContract.sol
   
   # Hardhat 插件
   npm install @nomiclabs/hardhat-etherscan
   ```

3. **测试覆盖率**
   - 单元测试覆盖所有函数
   - 集成测试
   - 模糊测试（Fuzzing）

### 审计前自查清单

- [ ] 重入防护（CEI 模式或 ReentrancyGuard）
- [ ] 访问控制检查
- [ ] 输入验证（require/assert）
- [ ] 整数溢出检查（0.8+ 自动）
- [ ] 外部调用返回值检查
- [ ] 随机数安全
- [ ] 时间戳使用合理
- [ ] 无 tx.origin
- [ ] Pull over Push 模式
- [ ] 紧急暂停功能
- [ ] 事件记录完整

### 部署阶段

1. **测试网充分测试**
   - Sepolia/Holesky
   - 模拟真实场景

2. **多签或 Timelock 控制**
   - 关键函数需多签
   - 升级有时间锁

3. **Bug Bounty**
   - 公开悬赏找漏洞

4. **监控与响应**
   - 异常交易监控
   - 紧急暂停机制

---
*下一章：DeFi 协议原理*
