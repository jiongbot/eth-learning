// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Strings.sol";

/**
 * @title LearningNFT
 * @dev ERC721 NFT 合约 - 学习非同质化代币
 * 
 * 学习要点：
 * - ERC721 标准（每个 token 唯一）
 * - NFT 元数据（name, description, image, attributes）
 * - 铸造机制（公开铸造、白名单、免费/付费）
 * - Token URI 与链下存储（IPFS/Arweave/中心化服务器）
 * 
 * ERC721 vs ERC20：
 * - ERC20: 同质化，可互换，余额制
 * - ERC721: 非同质化，唯一，ID 制
 */
contract LearningNFT is ERC721, ERC721URIStorage, ERC721Enumerable, Ownable {
    using Strings for uint256;
    
    // ============ 状态变量 ============
    
    // 当前 token ID 计数器
    uint256 private _nextTokenId;
    
    // 最大供应量
    uint256 public constant MAX_SUPPLY = 10000;
    
    // 铸造价格（0.01 ETH）
    uint256 public mintPrice = 0.01 ether;
    
    // 每个地址最大铸造数量
    uint256 public maxPerWallet = 5;
    
    // 基础 URI（元数据前缀）
    string private _baseTokenURI;
    
    // 合约级别 URI（OpenSea 等平台使用）
    string private _contractURI;
    
    // 铸造开关
    bool public mintingEnabled = false;
    
    // 白名单模式
    bool public whitelistOnly = true;
    
    // 白名单映射
    mapping(address => bool) public whitelist;
    
    // 每个地址已铸造数量
    mapping(address => uint256) public mintedPerWallet;
    
    // ============ 事件 ============
    
    event NFTMinted(
        address indexed minter,
        uint256 indexed tokenId,
        uint256 price,
        string tokenURI
    );
    event BaseURIChanged(string oldURI, string newURI);
    event MintPriceChanged(uint256 oldPrice, uint256 newPrice);
    event WhitelistStatusChanged(address indexed user, bool status);
    event MintingToggled(bool enabled);
    event WhitelistModeToggled(bool whitelistOnly);
    event FundsWithdrawn(address indexed to, uint256 amount);
    
    // ============ 错误定义 ============
    
    error MintingNotEnabled();
    error NotWhitelisted(address caller);
    error ExceedsMaxSupply(uint256 requested, uint256 remaining);
    error ExceedsWalletLimit(uint256 requested, uint256 limit);
    error InsufficientPayment(uint256 sent, uint256 required);
    error InvalidTokenId(uint256 tokenId);
    error WithdrawFailed();
    
    // ============ 构造函数 ============
    
    /**
     * @dev 构造函数
     * @param _name NFT 集合名称
     * @param _symbol NFT 集合符号
     * @param baseURI 基础元数据 URI
     */
    constructor(
        string memory _name,
        string memory _symbol,
        string memory baseURI
    ) ERC721(_name, _symbol) Ownable(msg.sender) {
        _baseTokenURI = baseURI;
        _nextTokenId = 1; // 从 1 开始，0 通常保留
    }
    
    // ============ 铸造功能 ============
    
    /**
     * @dev 铸造 NFT
     * @param _quantity 铸造数量
     * 
     * 要求：
     * - 铸造已开启
     * - 在白名单中（如果开启白名单模式）
     * - 不超过钱包限制
     * - 不超过总供应量
     * - 支付足够 ETH
     */
    function mint(uint256 _quantity) external payable {
        // 检查铸造开关
        if (!mintingEnabled) revert MintingNotEnabled();
        
        // 检查白名单
        if (whitelistOnly && !whitelist[msg.sender]) {
            revert NotWhitelisted(msg.sender);
        }
        
        // 检查支付金额
        uint256 totalCost = mintPrice * _quantity;
        if (msg.value < totalCost) {
            revert InsufficientPayment(msg.value, totalCost);
        }
        
        // 检查钱包限制
        if (mintedPerWallet[msg.sender] + _quantity > maxPerWallet) {
            revert ExceedsWalletLimit(
                mintedPerWallet[msg.sender] + _quantity,
                maxPerWallet
            );
        }
        
        // 检查总供应量
        if (_nextTokenId + _quantity > MAX_SUPPLY + 1) {
            revert ExceedsMaxSupply(_quantity, MAX_SUPPLY - _nextTokenId + 1);
        }
        
        // 执行铸造
        for (uint256 i = 0; i < _quantity; i++) {
            uint256 tokenId = _nextTokenId;
            _nextTokenId++;
            
            _safeMint(msg.sender, tokenId);
            mintedPerWallet[msg.sender]++;
            
            emit NFTMinted(msg.sender, tokenId, mintPrice, tokenURI(tokenId));
        }
        
        // 退还多余 ETH
        if (msg.value > totalCost) {
            payable(msg.sender).transfer(msg.value - totalCost);
        }
    }
    
    /**
     * @dev 免费铸造（仅所有者）- 用于空投、赠品
     * @param _to 接收地址
     * @param _quantity 数量
     */
    function freeMint(address _to, uint256 _quantity) external onlyOwner {
        if (_nextTokenId + _quantity > MAX_SUPPLY + 1) {
            revert ExceedsMaxSupply(_quantity, MAX_SUPPLY - _nextTokenId + 1);
        }
        
        for (uint256 i = 0; i < _quantity; i++) {
            uint256 tokenId = _nextTokenId;
            _nextTokenId++;
            
            _safeMint(_to, tokenId);
            emit NFTMinted(_to, tokenId, 0, tokenURI(tokenId));
        }
    }
    
    // ============ 管理员功能 ============
    
    /**
     * @dev 切换铸造开关
     */
    function toggleMinting() external onlyOwner {
        mintingEnabled = !mintingEnabled;
        emit MintingToggled(mintingEnabled);
    }
    
    /**
     * @dev 切换白名单模式
     */
    function toggleWhitelistMode() external onlyOwner {
        whitelistOnly = !whitelistOnly;
        emit WhitelistModeToggled(whitelistOnly);
    }
    
    /**
     * @dev 批量添加白名单
     */
    function addToWhitelist(address[] calldata _addresses) external onlyOwner {
        for (uint256 i = 0; i < _addresses.length; i++) {
            whitelist[_addresses[i]] = true;
            emit WhitelistStatusChanged(_addresses[i], true);
        }
    }
    
    /**
     * @dev 批量移除白名单
     */
    function removeFromWhitelist(address[] calldata _addresses) external onlyOwner {
        for (uint256 i = 0; i < _addresses.length; i++) {
            whitelist[_addresses[i]] = false;
            emit WhitelistStatusChanged(_addresses[i], false);
        }
    }
    
    /**
     * @dev 设置铸造价格
     */
    function setMintPrice(uint256 _newPrice) external onlyOwner {
        uint256 oldPrice = mintPrice;
        mintPrice = _newPrice;
        emit MintPriceChanged(oldPrice, _newPrice);
    }
    
    /**
     * @dev 设置钱包铸造限制
     */
    function setMaxPerWallet(uint256 _newLimit) external onlyOwner {
        maxPerWallet = _newLimit;
    }
    
    /**
     * @dev 设置基础 URI
     */
    function setBaseURI(string calldata _newBaseURI) external onlyOwner {
        string memory oldURI = _baseTokenURI;
        _baseTokenURI = _newBaseURI;
        emit BaseURIChanged(oldURI, _newBaseURI);
    }
    
    /**
     * @dev 设置合约 URI（OpenSea 集合信息）
     */
    function setContractURI(string calldata _newContractURI) external onlyOwner {
        _contractURI = _newContractURI;
    }
    
    /**
     * @dev 提取合约余额
     */
    function withdraw() external onlyOwner {
        uint256 balance = address(this).balance;
        if (balance == 0) revert WithdrawFailed();
        
        (bool success, ) = payable(owner()).call{value: balance}("");
        if (!success) revert WithdrawFailed();
        
        emit FundsWithdrawn(owner(), balance);
    }
    
    // ============ 查询功能 ============
    
    /**
     * @dev 获取合约信息
     */
    function getContractInfo() external view returns (
        uint256 totalMinted,
        uint256 maxSupply,
        uint256 currentPrice,
        bool isMintingEnabled,
        bool isWhitelistOnly,
        uint256 remainingSupply
    ) {
        return (
            _nextTokenId - 1,
            MAX_SUPPLY,
            mintPrice,
            mintingEnabled,
            whitelistOnly,
            MAX_SUPPLY - (_nextTokenId - 1)
        );
    }
    
    /**
     * @dev 获取用户的 NFT 列表
     */
    function getTokensOfOwner(address _owner) external view returns (uint256[] memory) {
        uint256 tokenCount = balanceOf(_owner);
        uint256[] memory tokenIds = new uint256[](tokenCount);
        
        for (uint256 i = 0; i < tokenCount; i++) {
            tokenIds[i] = tokenOfOwnerByIndex(_owner, i);
        }
        
        return tokenIds;
    }
    
    // ============ 重写函数 ============
    
    /**
     * @dev 返回基础 URI
     */
    function _baseURI() internal view override returns (string memory) {
        return _baseTokenURI;
    }
    
    /**
     * @dev 返回合约 URI
     */
    function contractURI() external view returns (string memory) {
        return _contractURI;
    }
    
    /**
     * @dev 必需的函数重写
     */
    function tokenURI(
        uint256 tokenId
    ) public view override(ERC721, ERC721URIStorage) returns (string memory) {
        return super.tokenURI(tokenId);
    }
    
    function supportsInterface(
        bytes4 interfaceId
    ) public view override(ERC721, ERC721Enumerable, ERC721URIStorage) returns (bool) {
        return super.supportsInterface(interfaceId);
    }
    
    function _increaseBalance(
        address account,
        uint128 value
    ) internal override(ERC721, ERC721Enumerable) {
        super._increaseBalance(account, value);
    }
    
    function _update(
        address to,
        uint256 tokenId,
        address auth
    ) internal override(ERC721, ERC721Enumerable) returns (address) {
        return super._update(to, tokenId, auth);
    }
}
