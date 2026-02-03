# 07 - 高级主题

## 代理模式与可升级合约

### 为什么需要升级？

- 修复漏洞
- 添加新功能
- 优化 gas

### 代理模式类型

| 模式 | 原理 | 优点 | 缺点 |
|------|------|------|------|
| **透明代理** | 管理员和用户的调用分离 | 安全 | 稍复杂 |
| **UUPS** | 升级逻辑在逻辑合约 | 省 gas | 逻辑合约需包含升级代码 |
| **Beacon** | 多个代理共享一个实现 | 批量升级 | 多一层调用 |

### 存储槽冲突

```solidity
// ❌ 危险：变量布局改变
contract V1 {
    uint256 public a;  // slot 0
    uint256 public b;  // slot 1
}

contract V2 {
    uint256 public a;  // slot 0
    uint256 public c;  // 新增，占 slot 1
    uint256 public b;  // 现在占 slot 2，但 V1 在 slot 1！
}

// ✅ 安全：只在末尾添加
contract V2Safe {
    uint256 public a;  // slot 0
    uint256 public b;  // slot 1
    uint256 public c;  // slot 2 - 新增
}
```

## Gas 优化技巧

### 1. 变量打包

```solidity
// ❌ 浪费 gas（每个 uint256 占一个 slot）
struct Bad {
    uint256 a;  // slot 0
    bool b;     // slot 1（只用了 1 字节）
    uint256 c;  // slot 2
}

// ✅ 优化打包
struct Good {
    uint128 a;  // slot 0: 16 字节
    uint128 c;  // slot 0: 16 字节（共 32 字节）
    bool b;     // slot 1: 1 字节
}
```

### 2. 使用 calldata

```solidity
// ❌ memory 复制数据
function bad(string memory data) external {}

// ✅ calldata 直接引用
function good(string calldata data) external {}
```

### 3. 短路优化

```solidity
// ❌ 总是检查两个条件
require(checkExpensive() && checkCheap());

// ✅ 便宜的先检查
require(checkCheap() && checkExpensive());
```

### 4. 使用 unchecked

```solidity
// 确定不会溢出时
unchecked {
    i++;
}
```

### 5. 事件比存储便宜

```solidity
// 历史数据用事件存储，更便宜
emit Action(msg.sender, amount);
// 而不是 mapping(uint256 => Action) history;
```

## 密码学应用

### Merkle 树

```
        Root
       /    \
     H12    H34
    /  \    /  \
   H1  H2  H3  H4
   |   |   |   |
  Tx1 Tx2 Tx3 Tx4
```

**使用场景：**
- 空投白名单
- 状态证明
- 批量验证

### 数字签名

```solidity
// 验证签名
function verify(
    bytes32 message,
    bytes memory signature,
    address signer
) public pure returns (bool) {
    bytes32 ethSignedMessage = keccak256(abi.encodePacked(
        "\x19Ethereum Signed Message:\n32",
        message
    ));
    
    (bytes32 r, bytes32 s, uint8 v) = splitSignature(signature);
    return ecrecover(ethSignedMessage, v, r, s) == signer;
}
```

**使用场景：**
- 元交易（gas 代付）
- 链下授权
- 白名单

## 跨链技术

### Layer 2

| 方案 | 类型 | 特点 |
|------|------|------|
| **Optimistic Rollup** | Optimism, Arbitrum | 欺诈证明，7 天退出期 |
| **ZK Rollup** | zkSync, StarkNet | 有效性证明，即时退出 |
| **Validium** | Immutable X | 数据链下，更便宜 |
| **Plasma** | 较少使用 | 子链，复杂 |

### 跨链桥

```
Ethereum          Bridge          Polygon
   |                 |                |
   |  Lock 1 ETH     |                |
   |---------------->|                |
   |                 |  Mint 1 wETH   |
   |                 |--------------->|
```

## MEV（最大可提取价值）

### 类型

1. **套利**：同一资产在不同 DEX 价格差异
2. **清算**：借贷协议头寸被清算
3. **三明治攻击**：Front-run + Back-run

### 防护

```solidity
// 设置滑点保护
function swap(uint256 minOut) external {
    uint256 actualOut = getAmountOut();
    require(actualOut >= minOut, "Slippage exceeded");
    // ...
}

// 使用 Flashbots（私有 mempool）
```

## 账户抽象（ERC-4337）

### 传统账户 vs 智能合约账户

| 特性 | EOA | 智能合约账户 |
|------|-----|--------------|
| 私钥 | 必须 | 可选 |
| 多签 | 不支持 | 支持 |
| 社交恢复 | 不支持 | 支持 |
| 批量交易 | 不支持 | 支持 |
| 自定义验证 | 不支持 | 支持 |

### 使用场景

- 钱包社交恢复
- 无 gas 交易（代付）
- 多操作原子执行

---
*学习路径完成！继续实践和探索...*
