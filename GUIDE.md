# ETH 学习项目 - 完整目录

## 📁 项目结构

```
eth-learning/
├── README.md                    # 项目介绍
├── package.json                 # 依赖配置
├── hardhat.config.js            # Hardhat 配置
├── .gitignore                   # Git 忽略规则
│
├── 📁 src/
│   └── 📁 contracts/            # 智能合约
│       ├── SimpleStorage.sol    # 基础存储合约
│       ├── Counter.sol          # 计数器合约
│       ├── LearningToken.sol    # ERC20 代币
│       ├── LearningNFT.sol      # ERC721 NFT
│       ├── MultiSigWallet.sol   # 多签钱包
│       ├── StakingPool.sol      # 质押池
│       ├── TokenSwap.sol        # AMM DEX
│       ├── VulnerableContract.sol # 安全漏洞示例
│       ├── DAO.sol              # 去中心化治理
│       ├── Auction.sol          # 拍卖合约（英式/荷兰式）
│       ├── Airdrop.sol          # 空投合约（Merkle/签名）
│       ├── Proxy.sol            # 可升级代理
│       ├── FlashLoan.sol        # 闪电贷
│       └── LendingPool.sol      # 借贷池
│
├── 📁 tests/                    # 测试文件
│   ├── SimpleStorage.test.js
│   ├── Counter.test.js
│   ├── LearningToken.test.js
│   ├── LearningNFT.test.js
│   ├── MultiSigWallet.test.js
│   ├── StakingPool.test.js
│   ├── TokenSwap.test.js
│   ├── VulnerableContract.test.js
│   ├── Auction.test.js
│   └── Proxy.test.js
│
├── 📁 scripts/                  # 部署脚本
│   ├── deploy.js                # 基础部署
│   ├── deploy-all.js            # 完整部署
│   └── interact.js              # 交互演示
│
├── 📁 docs/                     # 学习文档
│   ├── 01-basics.md             # 以太坊基础
│   ├── 02-solidity-basics.md    # Solidity 语法
│   ├── 03-security.md           # 智能合约安全
│   ├── 04-defi.md               # DeFi 协议
│   ├── 05-nft.md                # NFT 标准
│   ├── 06-tools.md              # 开发工具
│   └── 07-advanced.md           # 高级主题
│
└── 📁 deployments/              # 部署记录（自动生成）
```

## 📚 学习路径

### 阶段 1：基础（Week 1-2）
1. 阅读 `docs/01-basics.md` - 理解区块链基础
2. 阅读 `docs/02-solidity-basics.md` - 学习 Solidity 语法
3. 研究 `SimpleStorage.sol` 和 `Counter.sol`
4. 完成对应测试

### 阶段 2：代币标准（Week 3）
1. 研究 `LearningToken.sol` - ERC20
2. 研究 `LearningNFT.sol` - ERC721
3. 阅读 `docs/05-nft.md`
4. 部署自己的代币和 NFT

### 阶段 3：DeFi 协议（Week 4-5）
1. 研究 `TokenSwap.sol` - AMM 原理
2. 研究 `StakingPool.sol` - 质押机制
3. 研究 `LendingPool.sol` - 借贷协议
4. 阅读 `docs/04-defi.md`

### 阶段 4：安全与高级（Week 6-7）
1. 研究 `VulnerableContract.sol` - 常见漏洞
2. 阅读 `docs/03-security.md`
3. 研究 `Proxy.sol` - 可升级合约
4. 阅读 `docs/07-advanced.md`

### 阶段 5：综合项目（Week 8）
1. 部署完整系统
2. 编写自己的合约
3. 安全审计练习

## 🛠️ 常用命令

```bash
# 安装依赖
npm install

# 编译合约
npm run compile

# 运行测试
npm run test

# 查看 gas 报告
npm run test:gas

# 代码覆盖率
npm run coverage

# 启动本地节点
npm run node

# 部署合约
npm run deploy:all

# 合约交互演示
npm run interact
```

## 📖 合约清单

| 合约 | 类型 | 学习重点 |
|------|------|----------|
| SimpleStorage | 基础 | 状态变量、事件、修饰符 |
| Counter | 基础 | 递增/递减、溢出检查 |
| LearningToken | ERC20 | 代币标准、铸造销毁 |
| LearningNFT | ERC721 | NFT、白名单、版税 |
| MultiSigWallet | 多签 | m-of-n、交易生命周期 |
| StakingPool | DeFi | 质押、奖励计算 |
| TokenSwap | DeFi | AMM、恒定乘积 |
| VulnerableContract | 安全 | 重入、访问控制 |
| DAO | 治理 | 提案、投票、时间锁 |
| Auction | 拍卖 | 英式、荷兰式 |
| Airdrop | 工具 | Merkle 树、签名验证 |
| Proxy | 升级 | 代理模式、存储槽 |
| FlashLoan | 高级 | 闪电贷、套利 |
| LendingPool | DeFi | 借贷、清算 |

## 🔗 外部资源

- [Solidity 官方文档](https://docs.soliditylang.org/)
- [OpenZeppelin 合约](https://docs.openzeppelin.com/contracts/)
- [Ethereum.org](https://ethereum.org/developers)
- [Ethernaut 挑战](https://ethernaut.openzeppelin.com/)

---
*Happy Learning! 🚀*
