# 04 - DeFi 协议原理

## DEX（去中心化交易所）

### AMM（自动做市商）

**传统订单簿 vs AMM：**

| 特性 | 订单簿（Binance） | AMM（Uniswap） |
|------|------------------|----------------|
| 流动性来源 | 做市商挂单 | 流动性提供者存入 |
| 定价方式 | 买卖双方撮合 | 恒定乘积公式 |
| 无常损失 | 无 | 有 |
| 滑点 | 低流动性时大 | 与池子深度相关 |

**恒定乘积公式：**
```
x * y = k

x = Token A 储备
y = Token B 储备
k = 常数
```

**价格计算：**
```
价格 = y / x

买入 amountIn 的 Token A：
amountOut = (y * amountIn) / (x + amountIn)

考虑手续费（0.3%）：
amountInWithFee = amountIn * 997 / 1000
amountOut = (y * amountInWithFee) / (x + amountInWithFee)
```

### 流动性提供

**添加流动性：**
```solidity
// 首次添加
liquidity = sqrt(amountA * amountB)

// 后续添加
liquidityA = (amountA * totalLiquidity) / reserveA
liquidityB = (amountB * totalLiquidity) / reserveB
liquidity = min(liquidityA, liquidityB)
```

**移除流动性：**
```solidity
amountA = (liquidity * reserveA) / totalLiquidity
amountB = (liquidity * reserveB) / totalLiquidity
```

### 无常损失（Impermanent Loss）

**场景：**
- 存入时：1 ETH = 2000 USDC，存入 1 ETH + 2000 USDC
- 价格变化：1 ETH = 4000 USDC
- 池子自动平衡：套利者买入便宜 ETH

**损失计算：**
```
无常损失 = 2 * sqrt(price_ratio) / (1 + price_ratio) - 1

价格翻倍（2x）：损失约 5.7%
价格 3x：损失约 13.4%
价格 5x：损失约 25.5%
```

**缓解方案：**
- 选择相关性高的币对（如 ETH/stETH）
- 收取的交易费补偿损失
- 集中流动性（Uniswap V3）

## 借贷协议

### 超额抵押借贷

**流程：**
```
1. 存入抵押品（ETH，价值 $1000）
2. 借出资产（USDC，最多 $750）
3. 健康因子 = 抵押品价值 / 借款价值
4. 健康因子 < 1.0 时被清算
```

**关键参数：**
- **LTV（Loan to Value）**：最大借款比例（75%）
- **清算阈值**：触发清算的比例（80%）
- **清算罚金**：清算人获得的奖励（5-10%）

### 利率模型

**浮动利率公式：**
```
利用率 U = 借款总额 / 存款总额

借款利率 = 基础利率 + (U * 斜率)

示例：
- U < 80%：利率 = 2% + U * 10%
- U >= 80%：利率快速上升
```

**目的：**
- 利用率高时，鼓励还款、鼓励存款
- 利用率低时，鼓励借款

## 质押与收益

### 单币质押

```solidity
// 用户存入 Token，获得收益 Token
// 收益来源：协议通胀、交易费、借贷利息

奖励 = 质押金额 * 年化利率 * 时间 / 365
```

### 流动性挖矿

**双重收益：**
1. AMM 交易费（0.3%）
2. 平台代币奖励（如 UNI、SUSHI）

**风险：**
- 平台代币价格下跌
- 智能合约风险
- 无常损失

## 衍生品

### 永续合约（Perpetual）

**特点：**
- 无到期日
- 资金费率机制锚定现货价格

**资金费率：**
```
多头支付空头 = 市场看涨
空头支付多头 = 市场看跌

费率 = (标记价格 - 指数价格) / 指数价格
```

### 期权

**链上期权协议：**
- **美式期权**：随时行权
- **欧式期权**：到期行权

**难点：**
- 定价复杂（Black-Scholes）
- 流动性分散

## 稳定币

### 类型对比

| 类型 | 代表 | 抵押品 | 风险 |
|------|------|--------|------|
| 法币抵押 | USDT, USDC | 美元储备 | 中心化、审计 |
| 加密抵押 | DAI | 超额加密资产 | 清算风险 |
| 算法 | UST（已崩溃） | 无/部分 | 死亡螺旋 |

### DAI 机制

```
1. 存入 ETH（$150）
2. 生成 DAI（$100）
3. 必须保持抵押率 > 150%
4. 低于 150% 被清算
5. 偿还 DAI 可取回 ETH
```

## 跨链桥

### 类型

**锁定-铸造模式：**
```
以太坊锁定 1 ETH → 跨链消息 → Polygon 铸造 1 wETH
```

**流动性池模式：**
```
以太坊存入 USDC → 跨链消息 → Polygon 取出 USDC（来自池子）
```

### 风险

- 智能合约风险（Ronin 被盗 6 亿美元）
- 中心化风险（多签控制）
- 流动性不足

## DeFi 乐高

**组合示例：**
```
1. 在 Aave 存入 ETH 借 USDC
2. 在 Curve 用 USDC 提供流动性
3. 质押 LP 代币到 Convex
4. 用 cvxCRV 继续质押

收益 = 借款利息差 + 交易费 + CRV 奖励 + CVX 奖励
```

**风险叠加：**
- 每个协议都是风险点
- 闪电贷攻击可跨合约

## 关键指标

### TVL（Total Value Locked）
```
TVL = 协议中锁定的资产总价值
```

### APY vs APR
```
APR = 简单年化利率
APY = 复利年化利率 = (1 + APR/n)^n - 1

DeFi 通常说 APY，且可能包含代币奖励
```

### 滑点（Slippage）
```
滑点 = (预期价格 - 实际价格) / 预期价格

大额交易滑点大，应分批或使用聚合器
```

---
*下一章：NFT 与元数据*
