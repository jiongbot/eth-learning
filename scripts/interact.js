const { ethers } = require('hardhat');

/**
 * @dev 交互脚本 - 与合约交互示例
 * 
 * 使用方法：
 * npx hardhat run scripts/interact.js --network localhost
 */

async function main() {
    console.log('🎮 开始合约交互演示...\n');
    
    // 获取签名者
    const [owner, user1, user2] = await ethers.getSigners();
    console.log('👤 部署者:', owner.address);
    console.log('👤 用户 1:', user1.address);
    console.log('👤 用户 2:', user2.address);
    console.log();
    
    // ==================== SimpleStorage 交互 ====================
    console.log('📦 SimpleStorage 交互');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    
    const SimpleStorage = await ethers.getContractFactory('SimpleStorage');
    const simpleStorage = await SimpleStorage.deploy();
    await simpleStorage.waitForDeployment();
    console.log('✅ 部署地址:', await simpleStorage.getAddress());
    
    // 设置值
    const tx1 = await simpleStorage.set(42);
    await tx1.wait();
    console.log('📝 设置值: 42');
    
    // 读取值
    const value = await simpleStorage.get();
    console.log('📖 当前值:', value.toString());
    
    // 递增
    const tx2 = await simpleStorage.increment(8);
    await tx2.wait();
    console.log('➕ 递增 8');
    
    const newValue = await simpleStorage.get();
    console.log('📖 新值:', newValue.toString());
    console.log();
    
    // ==================== Counter 交互 ====================
    console.log('🔢 Counter 交互');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    
    const Counter = await ethers.getContractFactory('Counter');
    const counter = await Counter.deploy();
    await counter.waitForDeployment();
    console.log('✅ 部署地址:', await counter.getAddress());
    
    await (await counter.increment()).wait();
    await (await counter.increment()).wait();
    await (await counter.increment()).wait();
    
    const count = await counter.getCount();
    console.log('📊 计数器值:', count.toString());
    console.log();
    
    // ==================== LearningToken 交互 ====================
    console.log('🪙 LearningToken 交互');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    
    const LearningToken = await ethers.getContractFactory('LearningToken');
    const token = await LearningToken.deploy('Learning Token', 'LEARN', ethers.parseEther('1000000'));
    await token.waitForDeployment();
    console.log('✅ 部署地址:', await token.getAddress());
    
    // 查询余额
    const ownerBalance = await token.balanceOf(owner.address);
    console.log('💰 所有者余额:', ethers.formatEther(ownerBalance), 'LEARN');
    
    // 转账
    const transferAmount = ethers.parseEther('1000');
    await (await token.transfer(user1.address, transferAmount)).wait();
    console.log('💸 转账 1000 LEARN 给用户 1');
    
    const user1Balance = await token.balanceOf(user1.address);
    console.log('💰 用户 1 余额:', ethers.formatEther(user1Balance), 'LEARN');
    
    // 铸造
    const mintAmount = ethers.parseEther('5000');
    await (await token.mint(user2.address, mintAmount)).wait();
    console.log('🏭 铸造 5000 LEARN 给用户 2');
    
    const user2Balance = await token.balanceOf(user2.address);
    console.log('💰 用户 2 余额:', ethers.formatEther(user2Balance), 'LEARN');
    
    // 代币信息
    const info = await token.getTokenInfo();
    console.log('\n📋 代币信息:');
    console.log('  名称:', info.name_);
    console.log('  符号:', info.symbol_);
    console.log('  总供应:', ethers.formatEther(info.totalSupply_), 'LEARN');
    console.log();
    
    // ==================== StakingPool 交互 ====================
    console.log('🏦 StakingPool 交互');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    
    const StakingPool = await ethers.getContractFactory('StakingPool');
    const staking = await StakingPool.deploy();
    await staking.waitForDeployment();
    console.log('✅ 部署地址:', await staking.getAddress());
    
    // 充值奖励池
    await (await staking.fundRewardPool({ value: ethers.parseEther('10') })).wait();
    console.log('💰 充值 10 ETH 到奖励池');
    
    // 用户 1 质押
    const stakeAmount = ethers.parseEther('1');
    await (await staking.connect(user1).stake({ value: stakeAmount })).wait();
    console.log('🔒 用户 1 质押 1 ETH');
    
    // 查询质押信息
    const stakeInfo = await staking.getStakeInfo(user1.address);
    console.log('\n📋 用户 1 质押信息:');
    console.log('  质押金额:', ethers.formatEther(stakeInfo.amount), 'ETH');
    console.log('  待领取奖励:', ethers.formatEther(stakeInfo.pendingReward), 'ETH');
    
    // 模拟时间推移
    console.log('\n⏱️  模拟时间推移 30 天...');
    await ethers.provider.send('evm_increaseTime', [30 * 24 * 60 * 60]);
    await ethers.provider.send('evm_mine');
    
    // 再次查询奖励
    const stakeInfo2 = await staking.getStakeInfo(user1.address);
    console.log('  30 天后待领取奖励:', ethers.formatEther(stakeInfo2.pendingReward), 'ETH');
    console.log();
    
    // ==================== MultiSigWallet 交互 ====================
    console.log('🔐 MultiSigWallet 交互');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    
    const MultiSigWallet = await ethers.getContractFactory('MultiSigWallet');
    const multiSig = await MultiSigWallet.deploy(
        [owner.address, user1.address, user2.address],
        2  // 需要 2/3 确认
    );
    await multiSig.waitForDeployment();
    console.log('✅ 部署地址:', await multiSig.getAddress());
    
    // 存入 ETH
    await owner.sendTransaction({
        to: await multiSig.getAddress(),
        value: ethers.parseEther('5')
    });
    console.log('💰 存入 5 ETH');
    console.log('📊 钱包余额:', ethers.formatEther(await multiSig.getBalance()), 'ETH');
    
    // 提交交易
    await (await multiSig.submitTransaction(
        user2.address,
        ethers.parseEther('1'),
        '0x'
    )).wait();
    console.log('📝 提交转账 1 ETH 给用户 2 的交易');
    
    // 确认交易
    await (await multiSig.connect(user1).confirmTransaction(0)).wait();
    console.log('✅ 用户 1 确认交易');
    
    const txInfo = await multiSig.getTransaction(0);
    console.log('📊 当前确认数:', txInfo.confirmations.toString());
    
    // 执行交易
    const user2BalanceBefore = await ethers.provider.getBalance(user2.address);
    await (await multiSig.executeTransaction(0)).wait();
    const user2BalanceAfter = await ethers.provider.getBalance(user2.address);
    
    console.log('🚀 执行交易');
    console.log('💰 用户 2 收到:', ethers.formatEther(user2BalanceAfter - user2BalanceBefore), 'ETH');
    console.log();
    
    // ==================== 总结 ====================
    console.log('✨ 交互演示完成！');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    console.log('已交互合约:');
    console.log('  - SimpleStorage:', await simpleStorage.getAddress());
    console.log('  - Counter:', await counter.getAddress());
    console.log('  - LearningToken:', await token.getAddress());
    console.log('  - StakingPool:', await staking.getAddress());
    console.log('  - MultiSigWallet:', await multiSig.getAddress());
}

main()
    .then(() => {
        console.log('\n🎉 全部完成！');
        process.exit(0);
    })
    .catch((error) => {
        console.error('❌ 错误:', error);
        process.exit(1);
    });
