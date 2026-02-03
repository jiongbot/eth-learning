# 05 - NFT 与元数据

## ERC721 标准

### 核心接口

```solidity
interface IERC721 {
    // 查询
    function balanceOf(address owner) external view returns (uint256);
    function ownerOf(uint256 tokenId) external view returns (address);
    
    // 转账
    function transferFrom(address from, address to, uint256 tokenId) external;
    function safeTransferFrom(address from, address to, uint256 tokenId) external;
    function approve(address to, uint256 tokenId) external;
    function getApproved(uint256 tokenId) external view returns (address);
    function setApprovalForAll(address operator, bool approved) external;
    function isApprovedForAll(address owner, address operator) external view returns (bool);
    
    // 元数据
    function tokenURI(uint256 tokenId) external view returns (string memory);
}
```

### 与 ERC20 对比

| 特性 | ERC20 | ERC721 |
|------|-------|--------|
| 同质性 | 可互换 | 唯一 |
| 余额 | 数值 | NFT 列表 |
| 转账 | transfer(to, amount) | transferFrom(from, to, tokenId) |
| 标准函数 | 9 个 | 10 个 |

## 元数据结构

### 标准格式

```json
{
  "name": "Bored Ape #1234",
  "description": "The Bored Ape Yacht Club is a collection...",
  "image": "ipfs://QmYxT4.../image.png",
  "attributes": [
    {
      "trait_type": "Background",
      "value": "Blue"
    },
    {
      "trait_type": "Eyes",
      "value": "Laser"
    },
    {
      "trait_type": "Level",
      "display_type": "number",
      "value": 5
    },
    {
      "trait_type": "Stamina",
      "display_type": "boost_number",
      "value": 20
    },
    {
      "trait_type": "Generation",
      "display_type": "boost_percentage",
      "value": 50
    },
    {
      "trait_type": "Birthday",
      "display_type": "date",
      "value": 1640995200
    }
  ]
}
```

### 存储方案

| 方案 | 优点 | 缺点 | 成本 |
|------|------|------|------|
| 链上 | 永久、去中心化 | 贵、限制大 | 高 |
| IPFS | 去中心化、免费 | 需要 Pin | 低 |
| Arweave | 永久、一次性付费 | 较新 | 一次性 |
| 中心化服务器 | 便宜、灵活 | 可篡改、可能下线 | 低 |

## 铸造机制

### 常见模式

**1. 公开铸造（Public Mint）**
```solidity
function mint(uint256 quantity) external payable {
    require(totalSupply + quantity <= MAX_SUPPLY, "Exceeds supply");
    require(msg.value >= PRICE * quantity, "Insufficient payment");
    
    for (uint256 i = 0; i < quantity; i++) {
        _safeMint(msg.sender, nextTokenId++);
    }
}
```

**2. 白名单铸造（Allowlist）**
```solidity
mapping(address => bool) public whitelist;
mapping(address => uint256) public minted;

function allowlistMint(bytes32[] calldata proof) external payable {
    require(MerkleProof.verify(proof, merkleRoot, keccak256(abi.encodePacked(msg.sender))));
    require(minted[msg.sender] < MAX_PER_WALLET);
    
    minted[msg.sender]++;
    _safeMint(msg.sender, nextTokenId++);
}
```

**3. 荷兰拍卖（Dutch Auction）**
```solidity
uint256 public startPrice = 5 ether;
uint256 public endPrice = 0.5 ether;
uint256 public startTime;
uint256 public duration = 6 hours;

function getCurrentPrice() public view returns (uint256) {
    if (block.timestamp >= startTime + duration) {
        return endPrice;
    }
    
    uint256 elapsed = block.timestamp - startTime;
    uint256 priceDrop = ((startPrice - endPrice) * elapsed) / duration;
    return startPrice - priceDrop;
}
```

## 版税（Royalties）

### EIP-2981 标准

```solidity
interface IERC2981 {
    function royaltyInfo(
        uint256 tokenId,
        uint256 salePrice
    ) external view returns (
        address receiver,
        uint256 royaltyAmount
    );
}

// 实现示例
function royaltyInfo(
    uint256,
    uint256 salePrice
) external view override returns (address receiver, uint256 royaltyAmount) {
    receiver = royaltyRecipient;
    royaltyAmount = (salePrice * royaltyFee) / 10000;  // 例如 250 = 2.5%
}
```

### 版税争议

- OpenSea 曾可选版税
- Blur 等平台竞争
- 创作者收入下降

## 高级功能

### 可组合 NFT（ERC998）

```solidity
// NFT 可以拥有其他 NFT 或 ERC20
contract ComposableNFT is ERC721 {
    mapping(uint256 => address[]) public childContracts;
    mapping(uint256 => mapping(address => uint256[])) public childTokens;
    
    function getChild(
        address from,
        uint256 tokenId,
        address childContract,
        uint256 childTokenId
    ) external {
        // 接收子 NFT
    }
}
```

### 灵魂绑定代币（SBT）

```solidity
// 不可转让的 NFT
function _beforeTokenTransfer(
    address from,
    address to,
    uint256 tokenId
) internal override {
    require(from == address(0) || to == address(0), "Soulbound: non-transferable");
    super._beforeTokenTransfer(from, to, tokenId);
}
```

### 动态 NFT

```solidity
// 元数据可随时间/条件变化
function tokenURI(uint256 tokenId) public view override returns (string memory) {
    // 根据游戏进度、时间等返回不同 URI
    if (level[tokenId] >= 10) {
        return highLevelURI;
    }
    return baseURI;
}
```

## 市场机制

### 挂单（Listing）

```solidity
struct Listing {
    address seller;
    uint256 price;
    uint256 expiration;
}

mapping(uint256 => Listing) public listings;

function list(uint256 tokenId, uint256 price) external {
    require(ownerOf(tokenId) == msg.sender, "Not owner");
    require(getApproved(tokenId) == address(this), "Not approved");
    
    listings[tokenId] = Listing(msg.sender, price, block.timestamp + 7 days);
}

function buy(uint256 tokenId) external payable {
    Listing memory listing = listings[tokenId];
    require(msg.value >= listing.price, "Insufficient payment");
    require(block.timestamp < listing.expiration, "Expired");
    
    delete listings[tokenId];
    
    // 转账给卖家
    payable(listing.seller).transfer(listing.price * 975 / 1000);  // 97.5%
    
    // 版税
    (address royaltyReceiver, uint256 royalty) = royaltyInfo(tokenId, listing.price);
    payable(royaltyReceiver).transfer(royalty);
    
    // 平台费
    payable(owner()).transfer(address(this).balance);
    
    // 转移 NFT
    _transfer(listing.seller, msg.sender, tokenId);
}
```

### 拍卖

**英式拍卖：**
```solidity
struct Auction {
    address seller;
    uint256 startPrice;
    uint256 highestBid;
    address highestBidder;
    uint256 endTime;
}

function bid(uint256 tokenId) external payable {
    Auction storage auction = auctions[tokenId];
    require(msg.value > auction.highestBid, "Bid too low");
    require(block.timestamp < auction.endTime, "Auction ended");
    
    // 退还上一个出价
    if (auction.highestBidder != address(0)) {
        payable(auction.highestBidder).transfer(auction.highestBid);
    }
    
    auction.highestBid = msg.value;
    auction.highestBidder = msg.sender;
}
```

## Gas 优化

### 批量铸造

```solidity
// ❌ 逐个铸造（gas 高）
for (uint i = 0; i < 100; i++) {
    _safeMint(msg.sender, i);
}

// ✅ 使用 ERC721A（Azuki）
// 批量铸造几乎和单个一样便宜
```

### 延迟揭示

```solidity
// 铸造时不揭示，统一时间揭示
string public unrevealedURI = "ipfs://.../hidden.json";
bool public revealed = false;

function tokenURI(uint256 tokenId) public view override returns (string memory) {
    if (!revealed) {
        return unrevealedURI;
    }
    return string(abi.encodePacked(baseURI, tokenId.toString()));
}

function reveal() external onlyOwner {
    revealed = true;
}
```

---
*下一章：工具与资源*
