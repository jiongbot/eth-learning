// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title VulnerableContract
 * @dev 故意包含漏洞的合约 - 学习智能合约安全
 * 
 * ⚠️ 警告：此合约包含故意设计的漏洞，仅用于学习目的！
 * 永远不要将这些模式用于生产代码。
 * 
 * 涵盖的漏洞：
 * 1. 重入攻击（Reentrancy）
 * 2. 整数溢出/下溢（Solidity 0.8+ 已修复，但需了解历史）
 * 3. 访问控制缺失
 * 4. 随机数可预测
 * 5. 前端运行（Front-running）
 * 6. 拒绝服务（DoS）
 * 7. 时间戳依赖
 * 8. tx.origin 钓鱼
 */
contract VulnerableContract {
    
    // ============ 状态变量 ============
    
    mapping(address => uint256) public balances;
    uint256 public totalBalance;
    address public owner;
    
    // 用于"随机数"生成（可预测！）
    uint256 public lastBlockNumber;
    
    // 抽奖参与者
    address[] public participants;
    mapping(address => bool) public hasParticipated;
    
    // ============ 构造函数 ============
    
    constructor() {
        owner = msg.sender;
    }
    
    // ============ 漏洞 1: 重入攻击 ============
    
    /**
     * @dev ❌ 漏洞：重入攻击
     * 问题：先转账，后更新余额
     * 攻击者可以在 receive() 中再次调用 withdraw()
     * 
     * 修复方案：
     * 1. 先更新状态，后转账（Checks-Effects-Interactions 模式）
     * 2. 使用重入锁（nonReentrant 修饰符）
     * 3. 使用 transfer() 或 send() 限制 gas
     */
    function withdrawVulnerable() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "No balance");
        
        // ❌ 错误：先转账
        (bool success, ) = msg.sender.call{value: amount}("");
        require(success, "Transfer failed");
        
        // ❌ 后更新状态（此时攻击者已重入）
        balances[msg.sender] = 0;
        totalBalance -= amount;
    }
    
    /**
     * @dev ✅ 修复版本：重入防护
     */
    function withdrawSecure() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "No balance");
        
        // ✅ Checks-Effects-Interactions 模式
        // 1. Checks（require 检查）
        // 2. Effects（更新状态）
        balances[msg.sender] = 0;
        totalBalance -= amount;
        
        // 3. Interactions（外部调用）
        (bool success, ) = msg.sender.call{value: amount}("");
        require(success, "Transfer failed");
    }
    
    function deposit() external payable {
        balances[msg.sender] += msg.value;
        totalBalance += msg.value;
    }
    
    // ============ 漏洞 2: 访问控制缺失 ============
    
    /**
     * @dev ❌ 漏洞：任何人都可以调用
     * 问题：没有权限检查
     */
    function changeOwnerVulnerable(address newOwner) external {
        // ❌ 缺少权限检查
        owner = newOwner;
    }
    
    /**
     * @dev ✅ 修复版本：添加访问控制
     */
    function changeOwnerSecure(address newOwner) external {
        require(msg.sender == owner, "Not owner");
        require(newOwner != address(0), "Invalid address");
        owner = newOwner;
    }
    
    // ============ 漏洞 3: 可预测"随机数" ============
    
    /**
     * @dev ❌ 漏洞：使用区块数据生成随机数
     * 问题：矿工可以操控，攻击者可以预测
     */
    function participateVulnerable() external payable {
        require(msg.value >= 0.01 ether, "Min 0.01 ETH");
        require(!hasParticipated[msg.sender], "Already participated");
        
        // ❌ 可预测的"随机数"
        uint256 random = uint256(keccak256(abi.encodePacked(
            block.timestamp,
            block.number,
            msg.sender
        )));
        
        // 如果"随机数"能被 100 整除，立即获胜
        if (random % 100 == 0) {
            (bool success, ) = msg.sender.call{value: address(this).balance}("");
            require(success, "Transfer failed");
        }
        
        hasParticipated[msg.sender] = true;
        participants.push(msg.sender);
        lastBlockNumber = block.number;
    }
    
    /**
     * @dev ✅ 修复方案：使用 Chainlink VRF 或 commit-reveal 模式
     * 这里仅作示例，实际需使用预言机
     */
    function participateSecure() external payable {
        require(msg.value >= 0.01 ether, "Min 0.01 ETH");
        require(!hasParticipated[msg.sender], "Already participated");
        
        // ✅ 仅记录参与，随机数由后续区块的哈希决定（仍不完美）
        hasParticipated[msg.sender] = true;
        participants.push(msg.sender);
    }
    
    // ============ 漏洞 4: 拒绝服务（DoS）============
    
    /**
     * @dev ❌ 漏洞：通过 push 支付导致 DoS
     * 问题：如果某个参与者是恶意合约，会 revert 整个循环
     */
    function distributeRewardsVulnerable() external {
        require(msg.sender == owner, "Not owner");
        uint256 reward = address(this).balance / participants.length;
        
        // ❌ 如果某个转账失败，整个函数 revert
        for (uint256 i = 0; i < participants.length; i++) {
            (bool success, ) = participants[i].call{value: reward}("");
            require(success, "Transfer failed"); // ❌ 这会阻止所有人获得奖励
        }
    }
    
    /**
     * @dev ✅ 修复版本：拉取模式（Pull over Push）
     */
    mapping(address => uint256) public pendingRewards;
    
    function distributeRewardsSecure() external {
        require(msg.sender == owner, "Not owner");
        uint256 reward = address(this).balance / participants.length;
        
        // ✅ 记录奖励，让用户自己领取
        for (uint256 i = 0; i < participants.length; i++) {
            pendingRewards[participants[i]] += reward;
        }
    }
    
    function claimReward() external {
        uint256 reward = pendingRewards[msg.sender];
        require(reward > 0, "No reward");
        
        pendingRewards[msg.sender] = 0;
        (bool success, ) = msg.sender.call{value: reward}("");
        require(success, "Transfer failed");
    }
    
    // ============ 漏洞 5: 时间戳依赖 ============
    
    /**
     * @dev ❌ 漏洞：依赖 block.timestamp
     * 问题：矿工可以在 15 秒内操控时间戳
     */
    function isWinnerVulnerable() external view returns (bool) {
        // ❌ 矿工可以操控这个时间
        return block.timestamp % 2 == 0;
    }
    
    // ============ 漏洞 6: tx.origin 钓鱼 ============
    
    /**
     * @dev ❌ 漏洞：使用 tx.origin 进行权限检查
     * 问题：攻击者可以通过钓鱼合约绕过
     * 
     * 攻击场景：
     * 1. 攻击者部署钓鱼合约
     * 2. 诱骗用户调用钓鱼合约
     * 3. 钓鱼合约调用此函数
     * 4. tx.origin 是用户地址，通过检查
     */
    function transferOwnershipVulnerable(address newOwner) external {
        // ❌ 永远不要使用 tx.origin
        require(tx.origin == owner, "Not owner");
        owner = newOwner;
    }
    
    /**
     * @dev ✅ 修复：始终使用 msg.sender
     */
    function transferOwnershipSecure(address newOwner) external {
        require(msg.sender == owner, "Not owner");
        owner = newOwner;
    }
    
    // ============ 漏洞 7: 未检查的外部调用返回值 ============
    
    /**
     * @dev ❌ 漏洞：忽略 send 返回值
     */
    function sendRewardVulnerable(address to) external {
        require(msg.sender == owner, "Not owner");
        // ❌ send 可能失败，但代码继续执行
        to.send(1 ether);
    }
    
    /**
     * @dev ✅ 修复：检查返回值
     */
    function sendRewardSecure(address to) external {
        require(msg.sender == owner, "Not owner");
        // ✅ 检查返回值
        bool success = to.send(1 ether);
        require(success, "Send failed");
    }
    
    // ============ 辅助函数 ============
    
    receive() external payable {
        totalBalance += msg.value;
    }
    
    function getParticipants() external view returns (address[] memory) {
        return participants;
    }
}

/**
 * @title AttackContract
 * @dev 演示重入攻击的恶意合约
 */
contract AttackContract {
    VulnerableContract public target;
    address public attacker;
    
    constructor(address _target) {
        target = VulnerableContract(_target);
        attacker = msg.sender;
    }
    
    // 开始攻击
    function attack() external payable {
        require(msg.value >= 1 ether, "Need 1 ETH");
        target.deposit{value: msg.value}();
        target.withdrawVulnerable();
    }
    
    // 接收 ETH 时重入
    receive() external payable {
        if (address(target).balance >= 1 ether) {
            target.withdrawVulnerable();
        }
    }
    
    // 提取盗取的 ETH
    function withdraw() external {
        require(msg.sender == attacker, "Not attacker");
        payable(attacker).transfer(address(this).balance);
    }
}
