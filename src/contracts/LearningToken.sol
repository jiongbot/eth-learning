// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Pausable.sol";

/**
 * @title LearningToken
 * @dev ERC20 代币合约 - 学习以太坊代币标准
 * 
 * 学习要点：
 * - ERC20 标准接口（transfer, approve, transferFrom, balanceOf, totalSupply）
 * - OpenZeppelin 库的使用（安全、审计过的代码）
 * - 代币经济学基础（mint, burn, pause）
 * - 访问控制模式（Ownable）
 * 
 * ERC20 核心功能：
 * 1. transfer(to, amount) - 直接转账
 * 2. approve(spender, amount) - 授权第三方花费
 * 3. transferFrom(from, to, amount) - 代转账（需先授权）
 * 4. balanceOf(account) - 查询余额
 * 5. totalSupply() - 总供应量
 */
contract LearningToken is ERC20, Ownable, ERC20Burnable, ERC20Pausable {
    
    // 代币精度（小数位数），ETH 是 18 位
    uint8 private constant _DECIMALS = 18;
    
    // 最大供应量（封顶，防止无限通胀）
    uint256 public constant MAX_SUPPLY = 1_000_000_000 * 10**18; // 10 亿枚
    
    // 单次铸造上限（安全限制）
    uint256 public constant MINT_CAP = 10_000_000 * 10**18; // 1000 万枚
    
    // 事件定义
    event TokensMinted(address indexed to, uint256 amount, address indexed minter);
    event MaxSupplyReached(uint256 totalSupply);
    
    // 自定义错误（省 gas）
    error ExceedsMaxSupply(uint256 requested, uint256 remaining);
    error ExceedsMintCap(uint256 requested, uint256 cap);
    error ZeroAddressNotAllowed();
    error ZeroAmountNotAllowed();
    
    /**
     * @dev 构造函数
     * @param _name 代币全称
     * @param _symbol 代币符号（如 ETH, USDC）
     * @param _initialSupply 初始供应量
     * 
     * 注意：
     * - 构造函数只在部署时执行一次
     * - _mint 是内部函数，只能合约内部调用
     * - 初始供应量发送给部署者（msg.sender）
     */
    constructor(
        string memory _name,
        string memory _symbol,
        uint256 _initialSupply
    ) ERC20(_name, _symbol) Ownable(msg.sender) {
        if (_initialSupply > 0) {
            _mint(msg.sender, _initialSupply);
        }
    }
    
    /**
     * @dev 返回代币精度（默认 18）
     * 例如：精度 18 表示 1 代币 = 10^18 个最小单位
     * USDC 是 6 位精度
     */
    function decimals() public pure override returns (uint8) {
        return _DECIMALS;
    }
    
    /**
     * @dev 铸造新代币 - 仅所有者
     * @param _to 接收地址
     * @param _amount 铸造数量
     * 
     * 安全考虑：
     * - 检查铸造上限（单次）
     * - 检查总供应上限
     * - 检查非零地址
     */
    function mint(address _to, uint256 _amount) public onlyOwner whenNotPaused {
        // 输入验证
        if (_to == address(0)) revert ZeroAddressNotAllowed();
        if (_amount == 0) revert ZeroAmountNotAllowed();
        if (_amount > MINT_CAP) revert ExceedsMintCap(_amount, MINT_CAP);
        
        // 检查总供应上限
        uint256 newTotalSupply = totalSupply() + _amount;
        if (newTotalSupply > MAX_SUPPLY) {
            revert ExceedsMaxSupply(_amount, MAX_SUPPLY - totalSupply());
        }
        
        // 执行铸造
        _mint(_to, _amount);
        
        emit TokensMinted(_to, _amount, msg.sender);
        
        // 如果达到最大供应量，触发事件
        if (newTotalSupply == MAX_SUPPLY) {
            emit MaxSupplyReached(newTotalSupply);
        }
    }
    
    /**
     * @dev 批量铸造 - 给多个地址同时发币
     * @param _recipients 接收地址数组
     * @param _amounts 对应数量数组
     * 
     * 使用场景：空投、奖励分发
     */
    function batchMint(
        address[] calldata _recipients,
        uint256[] calldata _amounts
    ) external onlyOwner whenNotPaused {
        // 检查数组长度匹配
        require(_recipients.length == _amounts.length, "Array length mismatch");
        require(_recipients.length > 0, "Empty arrays");
        
        uint256 totalToMint = 0;
        
        // 计算总铸造量
        for (uint256 i = 0; i < _amounts.length; i++) {
            totalToMint += _amounts[i];
        }
        
        // 检查总供应上限
        if (totalSupply() + totalToMint > MAX_SUPPLY) {
            revert ExceedsMaxSupply(totalToMint, MAX_SUPPLY - totalSupply());
        }
        
        // 执行批量铸造
        for (uint256 i = 0; i < _recipients.length; i++) {
            if (_recipients[i] != address(0)) {
                _mint(_recipients[i], _amounts[i]);
                emit TokensMinted(_recipients[i], _amounts[i], msg.sender);
            }
        }
    }
    
    /**
     * @dev 暂停合约 - 紧急情况下使用
     * 暂停后：转账、铸造、销毁 都会被阻止
     */
    function pause() external onlyOwner {
        _pause();
    }
    
    /**
     * @dev 恢复合约
     */
    function unpause() external onlyOwner {
        _unpause();
    }
    
    /**
     * @dev 查询合约信息汇总
     * @return name_ 代币名称
     * @return symbol_ 代币符号
     * @return decimals_ 精度
     * @return totalSupply_ 总供应量
     * @return maxSupply_ 最大供应量
     * @return remainingSupply_ 剩余可铸造量
     */
    function getTokenInfo() external view returns (
        string memory name_,
        string memory symbol_,
        uint8 decimals_,
        uint256 totalSupply_,
        uint256 maxSupply_,
        uint256 remainingSupply_
    ) {
        return (
            name(),
            symbol(),
            decimals(),
            totalSupply(),
            MAX_SUPPLY,
            MAX_SUPPLY - totalSupply()
        );
    }
    
    /**
     * @dev 重写 _update 函数以支持 Pausable
     * 这是 Solidity 0.8+ 中 ERC20 和 Pausable 的集成方式
     */
    function _update(
        address from,
        address to,
        uint256 value
    ) internal override(ERC20, ERC20Pausable) {
        super._update(from, to, value);
    }
}
