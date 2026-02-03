const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('StakingPool', function () {
    let stakingPool;
    let owner, user1, user2;
    
    const MIN_STAKE = ethers.parseEther('0.01');
    const STAKE_AMOUNT = ethers.parseEther('1');
    
    beforeEach(async function () {
        [owner, user1, user2] = await ethers.getSigners();
        
        const StakingPool = await ethers.getContractFactory('StakingPool');
        stakingPool = await StakingPool.deploy();
        await stakingPool.waitForDeployment();
        
        // 充值奖励池
        await stakingPool.fundRewardPool({ value: ethers.parseEther('100') });
    });
    
    describe('质押', function () {
        it('用户可以质押 ETH', async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
            
            const stake = await stakingPool.stakes(user1.address);
            expect(stake.amount).to.equal(STAKE_AMOUNT);
        });
        
        it('质押金额必须大于最小值', async function () {
            await expect(
                stakingPool.connect(user1).stake({ value: ethers.parseEther('0.001') })
            ).to.be.revertedWithCustomError(stakingPool, 'InsufficientStake');
        });
        
        it('质押更新总质押量', async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
            expect(await stakingPool.totalStaked()).to.equal(STAKE_AMOUNT);
        });
        
        it('质押时触发事件', async function () {
            await expect(stakingPool.connect(user1).stake({ value: STAKE_AMOUNT }))
                .to.emit(stakingPool, 'Staked')
                .withArgs(user1.address, STAKE_AMOUNT, await ethers.provider.getBlock('latest').then(b => b.timestamp));
        });
        
        it('可以追加质押', async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
            
            const stake = await stakingPool.stakes(user1.address);
            expect(stake.amount).to.equal(STAKE_AMOUNT * BigInt(2));
        });
    });
    
    describe('奖励计算', function () {
        beforeEach(async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
        });
        
        it('初始奖励为 0', async function () {
            const pending = await stakingPool.calculatePendingReward(user1.address);
            expect(pending).to.equal(0);
        });
        
        it('时间推移后产生奖励', async function () {
            // 模拟时间推移（1 年）
            await ethers.provider.send('evm_increaseTime', [365 * 24 * 60 * 60]);
            await ethers.provider.send('evm_mine');
            
            const pending = await stakingPool.calculatePendingReward(user1.address);
            
            // 年化 10%，1 ETH * 10% = 0.1 ETH
            // 考虑精度，应该接近 0.1 ETH
            expect(pending).to.be.closeTo(
                ethers.parseEther('0.1'),
                ethers.parseEther('0.001')
            );
        });
        
        it('可以查询完整质押信息', async function () {
            await ethers.provider.send('evm_increaseTime', [30 * 24 * 60 * 60]); // 30 天
            await ethers.provider.send('evm_mine');
            
            const info = await stakingPool.getStakeInfo(user1.address);
            
            expect(info.amount).to.equal(STAKE_AMOUNT);
            expect(info.pendingReward).to.be.gt(0);
            expect(info.totalReward).to.be.gt(0);
        });
    });
    
    describe('解除质押', function () {
        beforeEach(async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
        });
        
        it('锁定期内解除有惩罚', async function () {
            const initialBalance = await ethers.provider.getBalance(user1.address);
            
            const tx = await stakingPool.connect(user1).withdraw(0); // 0 = 全部
            const receipt = await tx.wait();
            const gasCost = receipt.gasUsed * receipt.gasPrice;
            
            const finalBalance = await ethers.provider.getBalance(user1.address);
            const received = finalBalance - initialBalance + gasCost;
            
            // 应该收到少于 1 ETH（有 10% 惩罚）
            expect(received).to.be.lt(STAKE_AMOUNT);
        });
        
        it('锁定期后解除无惩罚', async function () {
            // 等待锁定期（7 天）
            await ethers.provider.send('evm_increaseTime', [7 * 24 * 60 * 60]);
            await ethers.provider.send('evm_mine');
            
            const initialBalance = await ethers.provider.getBalance(user1.address);
            
            const tx = await stakingPool.connect(user1).withdraw(0);
            const receipt = await tx.wait();
            const gasCost = receipt.gasUsed * receipt.gasPrice;
            
            const finalBalance = await ethers.provider.getBalance(user1.address);
            const received = finalBalance - initialBalance + gasCost;
            
            // 应该收到 1 ETH + 奖励
            expect(received).to.be.gt(STAKE_AMOUNT);
        });
        
        it('解除质押后余额清零', async function () {
            await ethers.provider.send('evm_increaseTime', [7 * 24 * 60 * 60]);
            await ethers.provider.send('evm_mine');
            
            await stakingPool.connect(user1).withdraw(0);
            
            const stake = await stakingPool.stakes(user1.address);
            expect(stake.amount).to.equal(0);
        });
        
        it('可以部分解除质押', async function () {
            await ethers.provider.send('evm_increaseTime', [7 * 24 * 60 * 60]);
            await ethers.provider.send('evm_mine');
            
            const halfAmount = STAKE_AMOUNT / BigInt(2);
            await stakingPool.connect(user1).withdraw(halfAmount);
            
            const stake = await stakingPool.stakes(user1.address);
            expect(stake.amount).to.equal(halfAmount);
        });
    });
    
    describe('领取奖励', function () {
        beforeEach(async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
            await ethers.provider.send('evm_increaseTime', [30 * 24 * 60 * 60]);
            await ethers.provider.send('evm_mine');
        });
        
        it('可以仅领取奖励', async function () {
            const pendingReward = await stakingPool.calculatePendingReward(user1.address);
            const initialBalance = await ethers.provider.getBalance(user1.address);
            
            const tx = await stakingPool.connect(user1).claimReward();
            const receipt = await tx.wait();
            const gasCost = receipt.gasUsed * receipt.gasPrice;
            
            const finalBalance = await ethers.provider.getBalance(user1.address);
            const received = finalBalance - initialBalance + gasCost;
            
            expect(received).to.be.closeTo(pendingReward, ethers.parseEther('0.0001'));
        });
        
        it('领取奖励后 pending 重置', async function () {
            await stakingPool.connect(user1).claimReward();
            
            const pending = await stakingPool.calculatePendingReward(user1.address);
            expect(pending).to.equal(0);
        });
        
        it('领取奖励不改变质押金额', async function () {
            await stakingPool.connect(user1).claimReward();
            
            const stake = await stakingPool.stakes(user1.address);
            expect(stake.amount).to.equal(STAKE_AMOUNT);
        });
    });
    
    describe('紧急模式', function () {
        beforeEach(async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
        });
        
        it('所有者可以开启紧急模式', async function () {
            await stakingPool.toggleEmergencyMode();
            expect(await stakingPool.emergencyMode()).to.be.true;
        });
        
        it('紧急模式下不能质押', async function () {
            await stakingPool.toggleEmergencyMode();
            
            await expect(
                stakingPool.connect(user2).stake({ value: STAKE_AMOUNT })
            ).to.be.revertedWithCustomError(stakingPool, 'EmergencyModeActive');
        });
        
        it('紧急模式下可以紧急提款', async function () {
            await stakingPool.toggleEmergencyMode();
            
            const initialBalance = await ethers.provider.getBalance(user1.address);
            
            const tx = await stakingPool.connect(user1).emergencyWithdraw();
            const receipt = await tx.wait();
            const gasCost = receipt.gasUsed * receipt.gasPrice;
            
            const finalBalance = await ethers.provider.getBalance(user1.address);
            const received = finalBalance - initialBalance + gasCost;
            
            // 紧急提款无惩罚
            expect(received).to.equal(STAKE_AMOUNT);
        });
        
        it('非紧急模式不能紧急提款', async function () {
            await expect(
                stakingPool.connect(user1).emergencyWithdraw()
            ).to.be.revertedWithCustomError(stakingPool, 'EmergencyModeNotActive');
        });
    });
    
    describe('管理员功能', function () {
        it('所有者可以设置利率', async function () {
            const newRate = 2000; // 20%
            await stakingPool.setInterestRate(newRate);
            
            expect(await stakingPool.annualInterestRate()).to.equal(newRate);
        });
        
        it('非所有者不能设置利率', async function () {
            await expect(
                stakingPool.connect(user1).setInterestRate(2000)
            ).to.be.revertedWithCustomError(stakingPool, 'NotOwner');
        });
        
        it('可以充值奖励池', async function () {
            const amount = ethers.parseEther('50');
            await stakingPool.fundRewardPool({ value: amount });
            
            expect(await stakingPool.rewardPool()).to.be.gte(amount);
        });
    });
    
    describe('统计信息', function () {
        it('可以获取池子统计', async function () {
            await stakingPool.connect(user1).stake({ value: STAKE_AMOUNT });
            await stakingPool.connect(user2).stake({ value: STAKE_AMOUNT });
            
            const stats = await stakingPool.getPoolStats();
            
            expect(stats.totalStaked_).to.equal(STAKE_AMOUNT * BigInt(2));
            expect(stats.currentAPR).to.equal(1000); // 10%
        });
    });
});
