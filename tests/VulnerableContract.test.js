const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('VulnerableContract - 安全测试', function () {
    let vulnerable;
    let attack;
    let owner, user1, attacker;
    
    beforeEach(async function () {
        [owner, user1, attacker] = await ethers.getSigners();
        
        const VulnerableContract = await ethers.getContractFactory('VulnerableContract');
        vulnerable = await VulnerableContract.deploy();
        await vulnerable.waitForDeployment();
        
        // 存入一些 ETH
        await owner.sendTransaction({
            to: await vulnerable.getAddress(),
            value: ethers.parseEther('10')
        });
    });
    
    describe('重入攻击', function () {
        it('攻击合约可以执行重入攻击', async function () {
            const AttackContract = await ethers.getContractFactory('AttackContract');
            attack = await AttackContract.deploy(await vulnerable.getAddress());
            await attack.waitForDeployment();
            
            // 存入 1 ETH
            await attack.connect(attacker).attack({ value: ethers.parseEther('1') });
            
            // 提取盗取的 ETH
            const balanceBefore = await ethers.provider.getBalance(attacker.address);
            await attack.connect(attacker).withdraw();
            const balanceAfter = await ethers.provider.getBalance(attacker.address);
            
            // 攻击者应该获得超过 1 ETH（包括合约的 ETH）
            const stolen = balanceAfter - balanceBefore;
            expect(stolen).to.be.gt(ethers.parseEther('1'));
            
            console.log('💀 重入攻击成功，盗取了:', ethers.formatEther(stolen), 'ETH');
        });
    });
    
    describe('访问控制', function () {
        it('任何人都可以调用 changeOwnerVulnerable', async function () {
            await vulnerable.connect(user1).changeOwnerVulnerable(user1.address);
            expect(await vulnerable.owner()).to.equal(user1.address);
        });
        
        it('changeOwnerSecure 需要权限', async function () {
            await expect(
                vulnerable.connect(user1).changeOwnerSecure(user1.address)
            ).to.be.revertedWith('Not owner');
        });
    });
    
    describe('tx.origin 钓鱼', function () {
        it('使用 tx.origin 的函数容易被攻击', async function () {
            // 这里只是演示，实际攻击需要部署钓鱼合约
            // 用户调用钓鱼合约 -> 钓鱼合约调用 vulnerable
            // tx.origin = 用户，msg.sender = 钓鱼合约
            
            // 验证当前 owner
            expect(await vulnerable.owner()).to.equal(owner.address);
        });
    });
});
