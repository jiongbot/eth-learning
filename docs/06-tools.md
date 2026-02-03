# 06 - 工具与资源

## 开发框架

### Hardhat（推荐）

```bash
# 安装
npm install --save-dev hardhat
npx hardhat init

# 常用命令
npx hardhat compile          # 编译
npx hardhat test             # 运行测试
npx hardhat node             # 启动本地节点
npx hardhat run scripts/deploy.js --network localhost
npx hardhat verify --network mainnet CONTRACT_ADDRESS
```

**hardhat.config.js：**
```javascript
require('@nomicfoundation/hardhat-toolbox');

module.exports = {
  solidity: '0.8.20',
  networks: {
    hardhat: { chainId: 1337 },
    sepolia: {
      url: process.env.ALCHEMY_URL,
      accounts: [process.env.PRIVATE_KEY]
    }
  },
  etherscan: {
    apiKey: process.env.ETHERSCAN_KEY
  }
};
```

### Foundry（Rust 编写，更快）

```bash
# 安装
curl -L https://foundry.paradigm.xyz | bash
foundryup

# 创建项目
forge init my-project

# 常用命令
forge build           # 编译
forge test            # 测试（支持模糊测试）
forge script          # 部署脚本
forge fmt             # 格式化
cast call             # 读取合约数据
```

### 对比

| 特性 | Hardhat | Foundry |
|------|---------|---------|
| 语言 | JavaScript | Rust/Solidity |
| 测试 | JS | Solidity |
| 速度 | 快 | 极快 |
| 调试 | 优秀 | 良好 |
| 生态 | 丰富 | 增长中 |

## 测试网水龙头

| 网络 | 水龙头 | 备注 |
|------|--------|------|
| Sepolia | sepoliafaucet.com | 推荐 |
| Sepolia | infura.io/faucet | 需注册 |
| Holesky | holesky-faucet.pk910.de | 挖矿式 |
| Mumbai | faucet.polygon.technology | Polygon |

## 区块链浏览器

- **Etherscan** (etherscan.io) - 以太坊主网
- **Sepolia Etherscan** - 测试网
- **OpenSea** - NFT 浏览器
- **Dune Analytics** - 链上数据分析

## 库与工具

### OpenZeppelin Contracts

```bash
npm install @openzeppelin/contracts
```

**常用合约：**
- `ERC20`, `ERC721`, `ERC1155` - 代币标准
- `Ownable`, `AccessControl` - 权限管理
- `ReentrancyGuard` - 重入防护
- `Pausable` - 紧急暂停
- `SafeMath` - 数学运算（0.8 前）

### 安全工具

```bash
# Slither - 静态分析
pip install slither-analyzer
slither .

# Mythril - 符号执行
pip install mythril
myth analyze contracts/MyContract.sol

# Echidna - 模糊测试
# Manticore - 符号执行
```

### 前端库

```bash
# Ethers.js
npm install ethers

# Web3.js
npm install web3

# wagmi（React 推荐）
npm install wagmi viem

# RainbowKit（钱包连接）
npm install @rainbow-me/rainbowkit
```

## 学习资源

### 文档

- [Solidity 官方文档](https://docs.soliditylang.org/)
- [Ethereum.org 开发者](https://ethereum.org/developers)
- [OpenZeppelin 文档](https://docs.openzeppelin.com/)
- [Uniswap V2 白皮书](https://uniswap.org/whitepaper.pdf)

### 课程

- [CryptoZombies](https://cryptozombies.io/) - 游戏化学习
- [Ethernaut](https://ethernaut.openzeppelin.com/) - 安全挑战
- [Speed Run Ethereum](https://speedrunethereum.com/)
- [Smart Contract Programmer](https://www.youtube.com/@smartcontractprogrammer)

### 书籍

- *Mastering Ethereum* - Andreas Antonopoulos
- *Smart Contract Security* - 各种审计报告

## 社区

- [Ethereum Stack Exchange](https://ethereum.stackexchange.com/)
- [r/ethdev](https://reddit.com/r/ethdev)
- [Discord: ETHGlobal](https://ethglobal.co/)
- [Telegram: Solidity 中文](https://t.me/solidity_cn)

## 常用命令速查

```bash
# 编译
npx hardhat compile

# 测试
npx hardhat test
npx hardhat test --grep "should transfer"

# 本地节点
npx hardhat node

# 部署
npx hardhat run scripts/deploy.js --network localhost
npx hardhat run scripts/deploy.js --network sepolia

# 验证
npx hardhat verify --network sepolia DEPLOYED_ADDRESS "Constructor Arg"

# Gas 报告
REPORT_GAS=true npx hardhat test

# 覆盖率
npx hardhat coverage
```

---
*项目文档完成！继续探索合约代码...*
