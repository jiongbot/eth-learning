// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title DAO
 * @dev 去中心化自治组织合约 - 学习治理机制
 * 
 * 学习要点：
 * - 提案生命周期
 * - 投票权重计算
 * - 时间锁（Timelock）
 * - 委托投票
 * 
 * 简化版治理流程：
 * 创建提案 → 投票期 → 排队 → 时间锁 → 执行
 */
contract DAO {
    
    // ============ 状态变量 ============
    
    // 治理代币（用于投票权重）
    address public governanceToken;
    
    // 时间锁合约地址
    address public timelock;
    
    // 投票延迟（区块数，创建提案后到可投票）
    uint256 public votingDelay = 1;
    
    // 投票期（区块数）
    uint256 public votingPeriod = 40320; // 约 7 天（按 15 秒/区块）
    
    // 提案通过阈值（需要 4% 的代币参与）
    uint256 public quorumVotes = 400; // 4% = 400 / 10000
    
    // 提案通过需要赞成票比例
    uint256 public proposalThreshold = 100; // 1% 代币可创建提案
    
    // 提案计数器
    uint256 public proposalCount;
    
    // 提案状态枚举
    enum ProposalState {
        Pending,      // 等待投票开始
        Active,       // 投票中
        Canceled,     // 已取消
        Defeated,     // 未通过
        Succeeded,    // 已通过
        Queued,       // 已排队
        Expired,      // 已过期
        Executed      // 已执行
    }
    
    // 提案结构体
    struct Proposal {
        uint256 id;
        address proposer;
        address[] targets;
        uint256[] values;
        bytes[] calldatas;
        string description;
        uint256 startBlock;
        uint256 endBlock;
        uint256 forVotes;
        uint256 againstVotes;
        uint256 abstainVotes;
        bool canceled;
        bool executed;
        mapping(address => bool) hasVoted;
    }
    
    // 投票记录
    struct Receipt {
        bool hasVoted;
        uint8 support; // 0=反对, 1=赞成, 2=弃权
        uint256 votes;
    }
    
    // 提案映射
    mapping(uint256 => Proposal) public proposals;
    
    // 投票收据
    mapping(uint256 => mapping(address => Receipt)) public receipts;
    
    // 委托映射：委托人 => 被委托人
    mapping(address => address) public delegates;
    
    // 投票权重快照
    mapping(address => mapping(uint256 => uint256)) public votes;
    
    // 时间锁队列
    mapping(bytes32 => bool) public queuedTransactions;
    uint256 public constant GRACE_PERIOD = 14 days;
    uint256 public constant DELAY = 2 days;
    
    // ============ 事件 ============
    
    event ProposalCreated(
        uint256 id,
        address proposer,
        address[] targets,
        uint256[] values,
        bytes[] calldatas,
        string description,
        uint256 startBlock,
        uint256 endBlock
    );
    event VoteCast(
        address indexed voter,
        uint256 proposalId,
        uint8 support,
        uint256 votes
    );
    event ProposalCanceled(uint256 id);
    event ProposalQueued(uint256 id, uint256 eta);
    event ProposalExecuted(uint256 id);
    event DelegateChanged(address indexed delegator, address indexed fromDelegate, address indexed toDelegate);
    
    // ============ 错误定义 ============
    
    error InvalidProposal();
    error ProposalNotActive();
    error AlreadyVoted();
    error InvalidSupportValue();
    error ProposalNotSucceeded();
    error ProposalNotQueued();
    error TransactionNotQueued();
    error TransactionStillLocked();
    error TransactionStale();
    error ExecutionFailed();
    error NotProposer();
    error VotingPeriodActive();
    
    // ============ 修饰符 ============
    
    modifier onlyTimelock() {
        require(msg.sender == timelock, "Not timelock");
        _;
    }
    
    // ============ 构造函数 ============
    
    constructor(address _governanceToken, address _timelock) {
        governanceToken = _governanceToken;
        timelock = _timelock;
    }
    
    // ============ 提案管理 ============
    
    /**
     * @dev 创建提案
     * @param targets 目标合约地址数组
     * @param values ETH 金额数组
     * @param calldatas 调用数据数组
     * @param description 提案描述
     * @return proposalId 提案 ID
     */
    function propose(
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory calldatas,
        string memory description
    ) external returns (uint256 proposalId) {
        require(targets.length == values.length, "Length mismatch");
        require(targets.length == calldatas.length, "Length mismatch");
        require(targets.length > 0, "Empty proposal");
        
        // 检查提案人是否有足够代币
        uint256 proposerVotes = getVotes(msg.sender, block.number - 1);
        require(proposerVotes >= proposalThreshold, "Below threshold");
        
        proposalCount++;
        proposalId = proposalCount;
        
        Proposal storage newProposal = proposals[proposalId];
        newProposal.id = proposalId;
        newProposal.proposer = msg.sender;
        newProposal.targets = targets;
        newProposal.values = values;
        newProposal.calldatas = calldatas;
        newProposal.description = description;
        newProposal.startBlock = block.number + votingDelay;
        newProposal.endBlock = block.number + votingDelay + votingPeriod;
        
        emit ProposalCreated(
            proposalId,
            msg.sender,
            targets,
            values,
            calldatas,
            description,
            newProposal.startBlock,
            newProposal.endBlock
        );
    }
    
    /**
     * @dev 对提案投票
     * @param proposalId 提案 ID
     * @param support 投票立场（0=反对, 1=赞成, 2=弃权）
     */
    function castVote(uint256 proposalId, uint8 support) external {
        if (state(proposalId) != ProposalState.Active) revert ProposalNotActive();
        if (support > 2) revert InvalidSupportValue();
        
        Proposal storage proposal = proposals[proposalId];
        if (proposal.hasVoted[msg.sender]) revert AlreadyVoted();
        
        // 获取投票权重（使用提案创建时的区块快照）
        uint256 voterVotes = getVotes(msg.sender, proposal.startBlock);
        
        proposal.hasVoted[msg.sender] = true;
        
        if (support == 0) {
            proposal.againstVotes += voterVotes;
        } else if (support == 1) {
            proposal.forVotes += voterVotes;
        } else {
            proposal.abstainVotes += voterVotes;
        }
        
        receipts[proposalId][msg.sender] = Receipt({
            hasVoted: true,
            support: support,
            votes: voterVotes
        });
        
        emit VoteCast(msg.sender, proposalId, support, voterVotes);
    }
    
    /**
     * @dev 取消提案（仅提案人，且在投票开始前）
     */
    function cancel(uint256 proposalId) external {
        Proposal storage proposal = proposals[proposalId];
        
        if (msg.sender != proposal.proposer) revert NotProposer();
        if (state(proposalId) != ProposalState.Pending) revert VotingPeriodActive();
        
        proposal.canceled = true;
        
        emit ProposalCanceled(proposalId);
    }
    
    /**
     * @dev 将通过的提案加入时间锁队列
     */
    function queue(uint256 proposalId) external {
        if (state(proposalId) != ProposalState.Succeeded) {
            revert ProposalNotSucceeded();
        }
        
        Proposal storage proposal = proposals[proposalId];
        
        // 计算执行时间（当前时间 + 延迟）
        uint256 eta = block.timestamp + DELAY;
        
        // 队列每个交易
        for (uint256 i = 0; i < proposal.targets.length; i++) {
            bytes32 txHash = keccak256(abi.encode(
                proposal.targets[i],
                proposal.values[i],
                proposal.calldatas[i],
                eta
            ));
            queuedTransactions[txHash] = true;
        }
        
        emit ProposalQueued(proposalId, eta);
    }
    
    /**
     * @dev 执行队列中的提案
     */
    function execute(uint256 proposalId) external payable {
        if (state(proposalId) != ProposalState.Queued) {
            revert ProposalNotQueued();
        }
        
        Proposal storage proposal = proposals[proposalId];
        proposal.executed = true;
        
        // 执行每个交易
        for (uint256 i = 0; i < proposal.targets.length; i++) {
            bytes32 txHash = keccak256(abi.encode(
                proposal.targets[i],
                proposal.values[i],
                proposal.calldatas[i],
                block.timestamp - DELAY // 假设刚刚过了延迟期
            ));
            
            if (!queuedTransactions[txHash]) revert TransactionNotQueued();
            
            (bool success, ) = proposal.targets[i].call{
                value: proposal.values[i]
            }(proposal.calldatas[i]);
            
            if (!success) revert ExecutionFailed();
            
            queuedTransactions[txHash] = false;
        }
        
        emit ProposalExecuted(proposalId);
    }
    
    // ============ 委托投票 ============
    
    /**
     * @dev 委托投票权
     * @param delegatee 被委托人地址
     */
    function delegate(address delegatee) external {
        address currentDelegate = delegates[msg.sender];
        delegates[msg.sender] = delegatee;
        
        emit DelegateChanged(msg.sender, currentDelegate, delegatee);
    }
    
    /**
     * @dev 获取某地址的投票权
     * @param account 账户地址
     * @param blockNumber 区块号（用于快照）
     */
    function getVotes(address account, uint256 blockNumber) public view returns (uint256) {
        // 简化版：假设代币合约有 balanceOfAt 函数
        // 实际应查询治理代币的历史余额
        address delegatee = delegates[account];
        if (delegatee == address(0)) {
            delegatee = account;
        }
        
        // 返回投票权重（这里简化处理）
        return votes[delegatee][blockNumber];
    }
    
    // ============ 状态查询 ============
    
    /**
     * @dev 获取提案当前状态
     */
    function state(uint256 proposalId) public view returns (ProposalState) {
        require(proposalCount >= proposalId && proposalId > 0, "Invalid proposal");
        
        Proposal storage proposal = proposals[proposalId];
        
        if (proposal.canceled) {
            return ProposalState.Canceled;
        }
        
        if (proposal.executed) {
            return ProposalState.Executed;
        }
        
        if (block.number <= proposal.startBlock) {
            return ProposalState.Pending;
        }
        
        if (block.number <= proposal.endBlock) {
            return ProposalState.Active;
        }
        
        // 投票结束，检查是否通过
        if (proposal.forVotes <= proposal.againstVotes) {
            return ProposalState.Defeated;
        }
        
        if (proposal.forVotes + proposal.abstainVotes < quorumVotes) {
            return ProposalState.Defeated;
        }
        
        // 检查是否已过期
        if (block.timestamp > proposal.endBlock * 15 + GRACE_PERIOD) {
            return ProposalState.Expired;
        }
        
        // 简化：假设已通过但未执行
        return ProposalState.Succeeded;
    }
    
    /**
     * @dev 获取提案信息
     */
    function getProposal(uint256 proposalId) external view returns (
        uint256 id,
        address proposer,
        string memory description,
        uint256 startBlock,
        uint256 endBlock,
        uint256 forVotes,
        uint256 againstVotes,
        uint256 abstainVotes,
        bool canceled,
        bool executed,
        ProposalState currentState
    ) {
        Proposal storage p = proposals[proposalId];
        return (
            p.id,
            p.proposer,
            p.description,
            p.startBlock,
            p.endBlock,
            p.forVotes,
            p.againstVotes,
            p.abstainVotes,
            p.canceled,
            p.executed,
            state(proposalId)
        );
    }
    
    /**
     * @dev 获取提案行动
     */
    function getActions(uint256 proposalId) external view returns (
        address[] memory targets,
        uint256[] memory values,
        bytes[] memory calldatas
    ) {
        Proposal storage p = proposals[proposalId];
        return (p.targets, p.values, p.calldatas);
    }
    
    /**
     * @dev 获取 Receipt
     */
    function getReceipt(uint256 proposalId, address voter) external view returns (Receipt memory) {
        return receipts[proposalId][voter];
    }
}
