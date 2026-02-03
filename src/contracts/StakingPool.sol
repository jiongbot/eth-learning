// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title StakingPool
 * @dev 质押池合约 - 学习 DeFi 质押机制
 * 
 * 学习要点：
 * - 质押/解除质押逻辑
 * - 奖励计算（按时间加权）
 * - 复利机制
 * - 紧急提款（逃生舱）
 * 
 * 奖励公式：
 * 奖励 = 质押金额 × 年化利率 × 质押天数 / 365
 */
contract StakingPool {
    
    // ============ 状态变量 ============
    
    // 质押信息
    struct Stake {
        uint256 amount;           // 质押金额
        uint256 startTime;        // 质押开始时间
        uint256 lastClaimTime;    // 上次领取奖励时间
        uint256 rewardDebt;       // 已计算但未领取的奖励
    }
    
    // 用户质押信息
    mapping(address => Stake) public stakes;
    
    // 总质押量
    uint256 public totalStaked;
    
    // 年化利率（基点，10000 = 100%）
    uint256 public annualInterestRate = 1000; // 默认 10%
    
    // 最小质押金额
    uint256 public minStakeAmount = 0.01 ether;
    
    // 最小质押时间（秒）
    uint256 public minStakeDuration = 7 days;
    
    // 提前解除惩罚比例（基点，1000 = 10%）
    uint256 public earlyWithdrawPenalty = 1000;
    
    // 合约拥有者
    address public owner;
    
    // 紧急模式
    bool public emergencyMode = false;
    
    // 奖励池余额
    uint256 public rewardPool;
    
    // ============ 事件 ============
    
    event Staked(address indexed user, uint256 amount, uint256 timestamp);
    event Withdrawn(address indexed user, uint256 principal, uint256 reward, uint256 timestamp);
    event RewardClaimed(address indexed user, uint256 reward, uint256 timestamp);
    event RewardPoolFunded(address indexed funder, uint256 amount);
    event EmergencyWithdraw(address indexed user, uint256 amount);
    event InterestRateChanged(uint256 oldRate, uint256 newRate);
    event EmergencyModeToggled(bool enabled);
    
    // ============ 错误定义 ============
    
    error InsufficientStake();
    error NoActiveStake();
    error StakeLocked(uint256 remainingTime);
    error InsufficientRewardPool();
    error ZeroAmountNotAllowed();
    error NotOwner();
    error EmergencyModeActive();
    error EmergencyModeNotActive();
    
    // ============ 修饰符 ============
    
    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }
    
    modifier whenNotEmergency() {
        if (emergencyMode) revert EmergencyModeActive();
        _;
    }
    
    // ============ 构造函数 ============
    
    constructor() {
        owner = msg.sender;
    }
    
    // ============ 核心功能 ============
    
    /**
     * @dev 质押 ETH
     * 要求：
     * - 金额 >= 最小质押金额
     * - 未处于紧急模式
     */
    function stake() external payable whenNotEmergency {
        if (msg.value < minStakeAmount) {
            revert InsufficientStake();
        }
        
        Stake storage userStake = stakes[msg.sender];
        
        // 如果已有质押，先结算当前奖励
        if (userStake.amount > 0) {
            userStake.rewardDebt += calculatePendingReward(msg.sender);
        } else {
            // 首次质押
            userStake.startTime = block.timestamp;
        }
        
        userStake.amount += msg.value;
        userStake.lastClaimTime = block.timestamp;
        totalStaked += msg.value;
        
        emit Staked(msg.sender, msg.value, block.timestamp);
    }
    
    /**
     * @dev 解除质押并领取奖励
     * @param _amount 要解除的金额（0 表示全部）
     * 
     * 注意：
     * - 如果提前解除，会有惩罚
     * - 奖励会自动结算
     */
    function withdraw(uint256 _amount) external {
        Stake storage userStake = stakes[msg.sender];
        
        if (userStake.amount == 0) revert NoActiveStake();
        
        uint256 withdrawAmount = _amount == 0 ? userStake.amount : _amount;
        if (withdrawAmount > userStake.amount) {
            withdrawAmount = userStake.amount;
        }
        
        // 计算奖励
        uint256 pendingReward = calculatePendingReward(msg.sender);
        uint256 totalReward = userStake.rewardDebt + pendingReward;
        
        // 检查是否在锁定期
        uint256 stakeDuration = block.timestamp - userStake.startTime;
        uint256 finalAmount = withdrawAmount;
        
        if (stakeDuration < minStakeDuration && !emergencyMode) {
            // 提前解除惩罚
            uint256 penalty = (withdrawAmount * earlyWithdrawPenalty) / 10000;
            finalAmount = withdrawAmount - penalty;
        }
        
        // 更新状态
        userStake.amount -= withdrawAmount;
        userStake.rewardDebt = 0;
        userStake.lastClaimTime = block.timestamp;
        totalStaked -= withdrawAmount;
        
        // 检查奖励池
        if (totalReward > rewardPool) {
            revert InsufficientRewardPool();
        }
        rewardPool -= totalReward;
        
        // 转账
        uint256 totalTransfer = finalAmount + totalReward;
        (bool success, ) = payable(msg.sender).call{value: totalTransfer}("");
        require(success, "Transfer failed");
        
        emit Withdrawn(msg.sender, finalAmount, totalReward, block.timestamp);
        
        // 如果全部取出，重置质押时间
        if (userStake.amount == 0) {
            userStake.startTime = 0;
        }
    }
    
    /**
     * @dev 仅领取奖励，不解除质押
     */
    function claimReward() external whenNotEmergency {
        Stake storage userStake = stakes[msg.sender];
        
        if (userStake.amount == 0) revert NoActiveStake();
        
        uint256 pendingReward = calculatePendingReward(msg.sender);
        uint256 totalReward = userStake.rewardDebt + pendingReward;
        
        if (totalReward == 0) revert ZeroAmountNotAllowed();
        if (totalReward > rewardPool) revert InsufficientRewardPool();
        
        // 重置奖励
        userStake.rewardDebt = 0;
        userStake.lastClaimTime = block.timestamp;
        rewardPool -= totalReward;
        
        // 转账奖励
        (bool success, ) = payable(msg.sender).call{value: totalReward}("");
        require(success, "Transfer failed");
        
        emit RewardClaimed(msg.sender, totalReward, block.timestamp);
    }
    
    /**
     * @dev 紧急提款（无奖励，可能有惩罚减免）
     * 仅在紧急模式下可用
     */
    function emergencyWithdraw() external {
        if (!emergencyMode) revert EmergencyModeNotActive();
        
        Stake storage userStake = stakes[msg.sender];
        uint256 amount = userStake.amount;
        
        if (amount == 0) revert NoActiveStake();
        
        // 重置状态
        delete stakes[msg.sender];
        totalStaked -= amount;
        
        // 转账（紧急模式下无惩罚）
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Transfer failed");
        
        emit EmergencyWithdraw(msg.sender, amount);
    }
    
    // ============ 奖励计算 ============
    
    /**
     * @dev 计算待领取奖励
     * @param _user 用户地址
     * @return 待领取奖励金额
     * 
     * 公式：
     * 奖励 = 质押金额 × 年化利率 × 经过时间 / (365天 × 10000)
     */
    function calculatePendingReward(address _user) public view returns (uint256) {
        Stake storage userStake = stakes[_user];
        
        if (userStake.amount == 0) return 0;
        
        uint256 timeElapsed = block.timestamp - userStake.lastClaimTime;
        uint256 reward = (
            userStake.amount *
            annualInterestRate *
            timeElapsed
        ) / (365 days * 10000);
        
        return reward;
    }
    
    /**
     * @dev 获取用户完整质押信息
     */
    function getStakeInfo(address _user) external view returns (
        uint256 amount,
        uint256 startTime,
        uint256 pendingReward,
        uint256 totalReward,
        uint256 lockRemaining
    ) {
        Stake storage s = stakes[_user];
        pendingReward = calculatePendingReward(_user);
        
        uint256 elapsed = block.timestamp > s.startTime ? block.timestamp - s.startTime : 0;
        lockRemaining = elapsed >= minStakeDuration ? 0 : minStakeDuration - elapsed;
        
        return (
            s.amount,
            s.startTime,
            pendingReward,
            s.rewardDebt + pendingReward,
            lockRemaining
        );
    }
    
    // ============ 管理员功能 ============
    
    /**
     * @dev 充值奖励池
     */
    function fundRewardPool() external payable {
        if (msg.value == 0) revert ZeroAmountNotAllowed();
        rewardPool += msg.value;
        emit RewardPoolFunded(msg.sender, msg.value);
    }
    
    /**
     * @dev 设置年化利率
     * @param _newRate 新利率（基点，10000 = 100%）
     */
    function setInterestRate(uint256 _newRate) external onlyOwner {
        uint256 oldRate = annualInterestRate;
        annualInterestRate = _newRate;
        emit InterestRateChanged(oldRate, _newRate);
    }
    
    /**
     * @dev 切换紧急模式
     */
    function toggleEmergencyMode() external onlyOwner {
        emergencyMode = !emergencyMode;
        emit EmergencyModeToggled(emergencyMode);
    }
    
    /**
     * @dev 设置最小质押金额
     */
    function setMinStakeAmount(uint256 _amount) external onlyOwner {
        minStakeAmount = _amount;
    }
    
    /**
     * @dev 设置最小质押时间
     */
    function setMinStakeDuration(uint256 _duration) external onlyOwner {
        minStakeDuration = _duration;
    }
    
    /**
     * @dev 提取剩余奖励（仅所有者，紧急情况下使用）
     */
    function withdrawRemainingRewards() external onlyOwner {
        uint256 amount = rewardPool;
        rewardPool = 0;
        (bool success, ) = payable(owner).call{value: amount}("");
        require(success, "Transfer failed");
    }
    
    // ============ 查询功能 ============
    
    /**
     * @dev 获取合约统计信息
     */
    function getPoolStats() external view returns (
        uint256 totalStaked_,
        uint256 rewardPool_,
        uint256 totalValueLocked,
        uint256 currentAPR
    ) {
        return (
            totalStaked,
            rewardPool,
            totalStaked + rewardPool,
            annualInterestRate
        );
    }
    
    /**
     * @dev 接收 ETH
     */
    receive() external payable {
        if (msg.sender != owner) {
            // 非所有者转入视为奖励池充值
            rewardPool += msg.value;
            emit RewardPoolFunded(msg.sender, msg.value);
        }
    }
}
