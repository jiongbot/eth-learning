const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('Counter', function () {
    let counter;
    let owner;
    
    beforeEach(async function () {
        [owner] = await ethers.getSigners();
        
        const Counter = await ethers.getContractFactory('Counter');
        counter = await Counter.deploy();
        await counter.waitForDeployment();
    });
    
    it('初始值为 0', async function () {
        expect(await counter.getCount()).to.equal(0);
    });
    
    it('递增正常工作', async function () {
        await counter.increment();
        expect(await counter.getCount()).to.equal(1);
        
        await counter.increment();
        expect(await counter.getCount()).to.equal(2);
    });
    
    it('递减正常工作', async function () {
        await counter.incrementBy(5);
        await counter.decrement();
        expect(await counter.getCount()).to.equal(4);
    });
    
    it('不能下溢', async function () {
        await expect(counter.decrement()).to.be.revertedWithCustomError(
            counter, 
            'CounterUnderflow'
        );
    });
    
    it('批量递增正常工作', async function () {
        await counter.incrementBy(100);
        expect(await counter.getCount()).to.equal(100);
    });
    
    it('重置正常工作', async function () {
        await counter.incrementBy(50);
        await counter.reset();
        expect(await counter.getCount()).to.equal(0);
    });
    
    it('递增触发事件', async function () {
        await expect(counter.increment())
            .to.emit(counter, 'CountChanged')
            .withArgs(1, 'increment');
    });
});
