const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('Proxy Upgrade Pattern', function () {
    let proxy;
    let logicV1;
    let logicV2;
    let owner;
    
    beforeEach(async function () {
        [owner] = await ethers.getSigners();
        
        // 部署逻辑合约 V1
        const LogicV1 = await ethers.getContractFactory('LogicV1');
        logicV1 = await LogicV1.deploy();
        await logicV1.waitForDeployment();
        
        // 部署代理
        const Proxy = await ethers.getContractFactory('Proxy');
        proxy = await Proxy.deploy(await logicV1.getAddress());
        await proxy.waitForDeployment();
        
        // 部署逻辑合约 V2
        const LogicV2 = await ethers.getContractFactory('LogicV2');
        logicV2 = await LogicV2.deploy();
        await logicV2.waitForDeployment();
    });
    
    describe('部署', function () {
        it('代理应该指向 V1', async function () {
            expect(await proxy.implementation()).to.equal(await logicV1.getAddress());
        });
        
        it('部署者是管理员', async function () {
            expect(await proxy.admin()).to.equal(owner.address);
        });
    });
    
    describe('升级', function () {
        it('管理员可以升级', async function () {
            await proxy.upgradeTo(await logicV2.getAddress());
            expect(await proxy.implementation()).to.equal(await logicV2.getAddress());
        });
        
        it('升级触发事件', async function () {
            await expect(proxy.upgradeTo(await logicV2.getAddress()))
                .to.emit(proxy, 'Upgraded')
                .withArgs(await logicV2.getAddress());
        });
    });
    
    describe('delegatecall', function () {
        it('通过代理调用 V1 函数', async function () {
            // 使用代理地址创建 V1 合约实例
            const proxyAsV1 = await ethers.getContractAt('LogicV1', await proxy.getAddress());
            
            // 初始化
            await proxyAsV1.initialize(owner.address);
            
            // 设置值
            await proxyAsV1.setValue(42);
            
            expect(await proxyAsV1.getValue()).to.equal(42);
        });
        
        it('升级后状态保持', async function () {
            const proxyAsV1 = await ethers.getContractAt('LogicV1', await proxy.getAddress());
            await proxyAsV1.initialize(owner.address);
            await proxyAsV1.setValue(100);
            
            // 升级
            await proxy.upgradeTo(await logicV2.getAddress());
            
            // 通过代理调用 V2
            const proxyAsV2 = await ethers.getContractAt('LogicV2', await proxy.getAddress());
            
            // 值应该保持
            expect(await proxyAsV2.value()).to.equal(100);
            
            // 可以使用 V2 的新功能
            await proxyAsV2.setMultiplier(2);
            expect(await proxyAsV2.getComputedValue()).to.equal(200);
        });
    });
});
