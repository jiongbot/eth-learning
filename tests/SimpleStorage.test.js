const { expect } = require('chai');
const { ethers } = require('hardhat');

/**
 * @dev SimpleStorage 测试套件
 * 
 * 学习要点：
 * - Hardhat 测试框架（基于 Mocha/Chai）
 * - 合约交互测试
 * - 事件监听测试
 * - 错误处理测试
 */
describe('SimpleStorage', function () {
    let simpleStorage;
    let owner;
    let addr1;
    let addr2;
    
    // 每个测试前部署新合约
    beforeEach(async function () {
        [owner, addr1, addr2] = await ethers.getSigners();
        
        const SimpleStorage = await ethers.getContractFactory('SimpleStorage');
        simpleStorage = await SimpleStorage.deploy();
        await simpleStorage.waitForDeployment();
    });
    
    describe('部署', function () {
        it('应该正确设置合约所有者', async function () {
            expect(await simpleStorage.owner()).to.equal(owner.address);
        });
        
        it('初始值应该为 0', async function () {
            expect(await simpleStorage.get()).to.equal(0);
        });
    });
    
    describe('存储功能', function () {
        it('所有者可以设置新值', async function () {
            await simpleStorage.set(42);
            expect(await simpleStorage.get()).to.equal(42);
        });
        
        it('非所有者不能设置值', async function () {
            // 使用 connect 切换调用者
            await expect(
                simpleStorage.connect(addr1).set(42)
            ).to.be.revertedWithCustomError(simpleStorage, 'NotOwner');
        });
        
        it('设置值时应该触发事件', async function () {
            await expect(simpleStorage.set(100))
                .to.emit(simpleStorage, 'ValueChanged')
                .withArgs(0, 100, owner.address);
        });
    });
    
    describe('递增功能', function () {
        it('可以递增数值', async function () {
            await simpleStorage.set(10);
            await simpleStorage.increment(5);
            expect(await simpleStorage.get()).to.equal(15);
        });
        
        it('递增应该触发事件', async function () {
            await simpleStorage.set(10);
            await expect(simpleStorage.increment(5))
                .to.emit(simpleStorage, 'ValueChanged')
                .withArgs(10, 15, owner.address);
        });
    });
    
    describe('所有权转移', function () {
        it('所有者可以转移所有权', async function () {
            await simpleStorage.transferOwnership(addr1.address);
            expect(await simpleStorage.owner()).to.equal(addr1.address);
        });
        
        it('不能转移到零地址', async function () {
            await expect(
                simpleStorage.transferOwnership(ethers.ZeroAddress)
            ).to.be.revertedWithCustomError(simpleStorage, 'InvalidValue');
        });
        
        it('转移后新所有者可以操作', async function () {
            await simpleStorage.transferOwnership(addr1.address);
            await simpleStorage.connect(addr1).set(999);
            expect(await simpleStorage.get()).to.equal(999);
        });
    });
    
    describe('信息查询', function () {
        it('可以获取完整信息', async function () {
            await simpleStorage.set(123);
            const info = await simpleStorage.getInfo();
            
            expect(info.value).to.equal(123);
            expect(info.contractOwner).to.equal(owner.address);
            expect(info.contractAddress).to.equal(await simpleStorage.getAddress());
        });
    });
});
