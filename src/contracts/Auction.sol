// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Strings.sol";

/**
 * @title EnglishAuction
 * @dev 英式拍卖合约 - 学习拍卖机制
 * 
 * 英式拍卖规则：
 * - 起拍价开始
 * - 买家出价必须高于当前最高价
 * - 拍卖结束后最高价者得标
 * - 其他买家可以取回出价
 */
contract EnglishAuction {
    
    // NFT 合约和代币 ID
    address public immutable nftContract;
    uint256 public immutable nftTokenId;
    
    // 卖家
    address payable public immutable seller;
    
    // 拍卖参数
    uint256 public startingPrice;
    uint256 public endTime;
    bool public ended;
    
    // 当前最高出价
    address public highestBidder;
    uint256 public highestBid;
    
    // 出价记录（用于退款）
    mapping(address => uint256) public pendingReturns;
    
    // 事件
    event AuctionStarted(uint256 startingPrice, uint256 endTime);
    event BidPlaced(address indexed bidder, uint256 amount);
    event BidWithdrawn(address indexed bidder, uint256 amount);
    event AuctionEnded(address winner, uint256 amount);
    
    // 错误
    error AuctionAlreadyEnded();
    error AuctionNotYetEnded();
    error BidTooLow(uint256 bid, uint256 required);
    error AlreadyHighestBidder();
    error NoBidToWithdraw();
    error TransferFailed();
    error NotSeller();
    
    modifier onlySeller() {
        if (msg.sender != seller) revert NotSeller();
        _;
    }
    
    modifier auctionNotEnded() {
        if (block.timestamp >= endTime || ended) revert AuctionAlreadyEnded();
        _;
    }
    
    modifier auctionEnded() {
        if (block.timestamp < endTime && !ended) revert AuctionNotYetEnded();
        _;
    }
    
    constructor(
        address _nftContract,
        uint256 _nftTokenId,
        uint256 _startingPrice,
        uint256 _duration
    ) {
        nftContract = _nftContract;
        nftTokenId = _nftTokenId;
        seller = payable(msg.sender);
        startingPrice = _startingPrice;
        endTime = block.timestamp + _duration;
        
        // 转移 NFT 到合约
        IERC721(_nftContract).transferFrom(msg.sender, address(this), _nftTokenId);
        
        emit AuctionStarted(_startingPrice, endTime);
    }
    
    /**
     * @dev 出价
     */
    function bid() external payable auctionNotEnded {
        uint256 minBid = highestBid == 0 ? startingPrice : highestBid + 1;
        
        if (msg.value < minBid) {
            revert BidTooLow(msg.value, minBid);
        }
        
        if (msg.sender == highestBidder) {
            revert AlreadyHighestBidder();
        }
        
        // 退还上一个最高出价
        if (highestBidder != address(0)) {
            pendingReturns[highestBidder] += highestBid;
        }
        
        highestBidder = msg.sender;
        highestBid = msg.value;
        
        emit BidPlaced(msg.sender, msg.value);
    }
    
    /**
     * @dev 取回出价（非最高出价者）
     */
    function withdraw() external returns (bool) {
        uint256 amount = pendingReturns[msg.sender];
        if (amount == 0) revert NoBidToWithdraw();
        
        pendingReturns[msg.sender] = 0;
        
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        if (!success) {
            pendingReturns[msg.sender] = amount;
            revert TransferFailed();
        }
        
        emit BidWithdrawn(msg.sender, amount);
        return true;
    }
    
    /**
     * @dev 结束拍卖
     */
    function endAuction() external auctionEnded {
        if (ended) revert AuctionAlreadyEnded();
        
        ended = true;
        
        if (highestBidder != address(0)) {
            // 转移 NFT 给赢家
            IERC721(nftContract).transferFrom(address(this), highestBidder, nftTokenId);
            
            // 转移 ETH 给卖家
            (bool success, ) = seller.call{value: highestBid}("");
            if (!success) revert TransferFailed();
        } else {
            // 无人出价，退还 NFT
            IERC721(nftContract).transferFrom(address(this), seller, nftTokenId);
        }
        
        emit AuctionEnded(highestBidder, highestBid);
    }
    
    /**
     * @dev 延长拍卖时间（防止狙击）
     */
    function extendAuction(uint256 _additionalTime) external onlySeller auctionNotEnded {
        endTime += _additionalTime;
    }
    
    /**
     * @dev 获取拍卖信息
     */
    function getAuctionInfo() external view returns (
        address nftContract_,
        uint256 nftTokenId_,
        address seller_,
        uint256 startingPrice_,
        uint256 highestBid_,
        address highestBidder_,
        uint256 endTime_,
        bool ended_,
        uint256 timeRemaining
    ) {
        return (
            nftContract,
            nftTokenId,
            seller,
            startingPrice,
            highestBid,
            highestBidder,
            endTime,
            ended,
            block.timestamp < endTime ? endTime - block.timestamp : 0
        );
    }
}

/**
 * @title DutchAuction
 * @dev 荷兰拍卖合约 - 价格递减拍卖
 * 
 * 荷兰拍卖规则：
 * - 从高价开始
 * - 价格随时间线性下降
 * - 第一个出价者得标
 */
contract DutchAuction {
    
    address public immutable nftContract;
    uint256 public immutable nftTokenId;
    address payable public immutable seller;
    
    // 价格参数
    uint256 public startPrice;
    uint256 public endPrice;
    uint256 public startTime;
    uint256 public duration;
    
    bool public sold;
    
    event AuctionStarted(uint256 startPrice, uint256 endPrice, uint256 duration);
    event Purchased(address buyer, uint256 price);
    
    error AlreadySold();
    error AuctionExpired();
    error InsufficientPayment(uint256 sent, uint256 required);
    error TransferFailed();
    
    constructor(
        address _nftContract,
        uint256 _nftTokenId,
        uint256 _startPrice,
        uint256 _endPrice,
        uint256 _duration
    ) {
        require(_startPrice > _endPrice, "Start price must be > end price");
        
        nftContract = _nftContract;
        nftTokenId = _nftTokenId;
        seller = payable(msg.sender);
        startPrice = _startPrice;
        endPrice = _endPrice;
        startTime = block.timestamp;
        duration = _duration;
        
        IERC721(_nftContract).transferFrom(msg.sender, address(this), _nftTokenId);
        
        emit AuctionStarted(_startPrice, _endPrice, _duration);
    }
    
    /**
     * @dev 获取当前价格
     */
    function getCurrentPrice() public view returns (uint256) {
        if (block.timestamp >= startTime + duration) {
            return endPrice;
        }
        
        uint256 elapsed = block.timestamp - startTime;
        uint256 priceDrop = ((startPrice - endPrice) * elapsed) / duration;
        
        return startPrice - priceDrop;
    }
    
    /**
     * @dev 购买
     */
    function buy() external payable {
        if (sold) revert AlreadySold();
        if (block.timestamp >= startTime + duration) revert AuctionExpired();
        
        uint256 currentPrice = getCurrentPrice();
        if (msg.value < currentPrice) {
            revert InsufficientPayment(msg.value, currentPrice);
        }
        
        sold = true;
        
        // 转移 NFT
        IERC721(nftContract).transferFrom(address(this), msg.sender, nftTokenId);
        
        // 转移 ETH 给卖家
        (bool success, ) = seller.call{value: currentPrice}("");
        if (!success) revert TransferFailed();
        
        // 退还多余 ETH
        if (msg.value > currentPrice) {
            (success, ) = payable(msg.sender).call{value: msg.value - currentPrice}("");
            if (!success) revert TransferFailed();
        }
        
        emit Purchased(msg.sender, currentPrice);
    }
}

interface IERC721 {
    function transferFrom(address from, address to, uint256 tokenId) external;
}
