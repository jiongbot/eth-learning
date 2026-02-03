// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title MerkleAirdrop
 * @dev Merkle 树空投 - 学习 Merkle 证明
 * 
 * Merkle 树优势：
 * - 链上只需存储一个根哈希（32 字节）
 * - 可以空投给成千上万个地址
 * - 用户自行证明自己在白名单中
 */
contract MerkleAirdrop {
    
    // Merkle 根
    bytes32 public merkleRoot;
    
    // 已领取记录
    mapping(address => bool) public hasClaimed;
    
    // 每次空投数量
    uint256 public claimAmount;
    
    // 空投代币合约（可选，这里用 ETH 演示）
    bool public isEthAirdrop;
    
    // 事件
    event Claimed(address indexed claimant, uint256 amount);
    event MerkleRootUpdated(bytes32 newRoot);
    
    // 错误
    error AlreadyClaimed();
    error InvalidProof();
    error InsufficientBalance();
    error TransferFailed();
    
    constructor(bytes32 _merkleRoot, uint256 _claimAmount, bool _isEthAirdrop) {
        merkleRoot = _merkleRoot;
        claimAmount = _claimAmount;
        isEthAirdrop = _isEthAirdrop;
    }
    
    /**
     * @dev 领取空投
     * @param proof Merkle 证明（从叶子到根的路径）
     */
    function claim(bytes32[] calldata proof) external {
        if (hasClaimed[msg.sender]) revert AlreadyClaimed();
        
        // 验证 Merkle 证明
        bytes32 leaf = keccak256(abi.encodePacked(msg.sender));
        if (!verify(proof, merkleRoot, leaf)) {
            revert InvalidProof();
        }
        
        hasClaimed[msg.sender] = true;
        
        if (isEthAirdrop) {
            if (address(this).balance < claimAmount) revert InsufficientBalance();
            
            (bool success, ) = payable(msg.sender).call{value: claimAmount}("");
            if (!success) revert TransferFailed();
        }
        
        emit Claimed(msg.sender, claimAmount);
    }
    
    /**
     * @dev 验证 Merkle 证明
     * @param proof 证明路径
     * @param root Merkle 根
     * @param leaf 叶子节点
     */
    function verify(
        bytes32[] memory proof,
        bytes32 root,
        bytes32 leaf
    ) internal pure returns (bool) {
        bytes32 computedHash = leaf;
        
        for (uint256 i = 0; i < proof.length; i++) {
            bytes32 proofElement = proof[i];
            
            if (computedHash <= proofElement) {
                computedHash = keccak256(abi.encodePacked(computedHash, proofElement));
            } else {
                computedHash = keccak256(abi.encodePacked(proofElement, computedHash));
            }
        }
        
        return computedHash == root;
    }
    
    /**
     * @dev 更新 Merkle 根（用于新一轮空投）
     */
    function updateMerkleRoot(bytes32 _newRoot) external {
        // 实际应有权限控制
        merkleRoot = _newRoot;
        emit MerkleRootUpdated(_newRoot);
    }
    
    /**
     * @dev 检查地址是否在白名单中（链下预检查）
     */
    function isEligible(
        address claimant,
        bytes32[] calldata proof
    ) external view returns (bool) {
        if (hasClaimed[claimant]) return false;
        
        bytes32 leaf = keccak256(abi.encodePacked(claimant));
        return verify(proof, merkleRoot, leaf);
    }
    
    receive() external payable {}
}

/**
 * @title SignatureAirdrop
 * @dev 签名验证空投 - 使用链下签名授权
 * 
 * 优势：
 * - 无需 Merkle 树
 * - 可以动态添加白名单
 * - 中心化签名，链上验证
 */
contract SignatureAirdrop {
    
    // 签名者地址
    address public signer;
    
    // 已领取记录（防止重放）
    mapping(address => bool) public hasClaimed;
    
    // 每次空投数量
    uint256 public claimAmount;
    
    // nonce 记录（防止签名重放）
    mapping(address => uint256) public nonces;
    
    event Claimed(address indexed claimant, uint256 amount, uint256 nonce);
    event SignerUpdated(address newSigner);
    
    error AlreadyClaimed();
    error InvalidSignature();
    error InsufficientBalance();
    error TransferFailed();
    
    constructor(address _signer, uint256 _claimAmount) {
        signer = _signer;
        claimAmount = _claimAmount;
    }
    
    /**
     * @dev 领取空投
     * @param signature 签名
     */
    function claim(bytes calldata signature) external {
        if (hasClaimed[msg.sender]) revert AlreadyClaimed();
        
        uint256 nonce = nonces[msg.sender];
        
        // 构造消息哈希
        bytes32 messageHash = keccak256(abi.encodePacked(msg.sender, nonce, address(this)));
        bytes32 ethSignedMessageHash = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", messageHash));
        
        // 验证签名
        if (!verifySignature(ethSignedMessageHash, signature, signer)) {
            revert InvalidSignature();
        }
        
        hasClaimed[msg.sender] = true;
        nonces[msg.sender] = nonce + 1;
        
        if (address(this).balance < claimAmount) revert InsufficientBalance();
        
        (bool success, ) = payable(msg.sender).call{value: claimAmount}("");
        if (!success) revert TransferFailed();
        
        emit Claimed(msg.sender, claimAmount, nonce);
    }
    
    /**
     * @dev 验证签名
     */
    function verifySignature(
        bytes32 _messageHash,
        bytes memory _signature,
        address _expectedSigner
    ) internal pure returns (bool) {
        (bytes32 r, bytes32 s, uint8 v) = splitSignature(_signature);
        address recovered = ecrecover(_messageHash, v, r, s);
        return recovered == _expectedSigner;
    }
    
    /**
     * @dev 分割签名
     */
    function splitSignature(bytes memory sig) internal pure returns (bytes32 r, bytes32 s, uint8 v) {
        require(sig.length == 65, "Invalid signature length");
        
        assembly {
            r := mload(add(sig, 32))
            s := mload(add(sig, 64))
            v := byte(0, mload(add(sig, 96)))
        }
    }
    
    receive() external payable {}
}
