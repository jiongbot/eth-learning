const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('TokenSwap', function () {
    let tokenA, tokenB, swap;
    let owner, user1, user2;
    
    const INITIAL_MINT = ethers.parseEther('10000');
    
    beforeEach(async function () {
        [owner, user1, user2] = await ethers.getSigners();
        
        // 部署两个 ERC20 代币
        const LearningToken = await ethers.getContractFactory('LearningToken');
        tokenA = await LearningToken.deploy('Token A', 'TKA', INITIAL_MINT);
        tokenB = await LearningToken.deploy('Token B', 'TKB', INITIAL_MINT);
        
        await tokenA.waitForDeployment();
        await tokenB.waitForDeployment();
        
        // 部署交换合约
        const TokenSwap = await ethers.getContractFactory('TokenSwap');
        swap = await TokenSwap.deploy(await tokenA.getAddress(), await tokenB.getAddress());
        await swap.waitForDeployment();
        
        // 给用户提供代币
        await tokenA.transfer(user1.address, ethers.parseEther('1000'));
        await tokenB.transfer(user1.address, ethers.parseEther('1000'));
        await tokenA.transfer(user2.address, ethers.parseEther('1000'));
        await tokenB.transfer(user2.address, ethers.parseEther('1000'));
    });
    
    describe('部署', function () {
        it('应该正确设置代币地址', async function () {
            expect(await swap.tokenA()).to.equal(await tokenA.getAddress());
            expect(await swap.tokenB()).to.equal(await tokenB.getAddress());
        });
        
        it('初始储备为 0', async function () {
            expect(await swap.reserveA()).to.equal(0);
            expect(await swap.reserveB()).to.equal(0);
        });
    });
    
    describe('添加流动性', function () {
        it('可以添加初始流动性', async function () {
            const amountA = ethers.parseEther('100');
            const amountB = ethers.parseEther('200');
            
            await tokenA.connect(user1).approve(await swap.getAddress(), amountA);
            await tokenB.connect(user1).approve(await swap.getAddress(), amountB);
            
            await swap.connect(user1).addLiquidity(amountA, amountB);
            
            expect(await swap.reserveA()).to.equal(amountA);
            expect(await swap.reserveB()).to.equal(amountB);
        });
        
        it('首次流动性获得 sqrt(a*b) 份额', async function () {
            const amountA = ethers.parseEther('100');
            const amountB = ethers.parseEther('400');
            
            await tokenA.connect(user1).approve(await swap.getAddress(), amountA);
            await tokenB.connect(user1).approve(await swap.getAddress(), amountB);
            
            await swap.connect(user1).addLiquidity(amountA, amountB);
            
            // sqrt(100 * 400) = sqrt(40000) = 200
            const expectedLiquidity = ethers.parseEther('200');
            expect(await swap.liquidity(user1.address)).to.equal(expectedLiquidity);
        });
        
        it('后续流动性按比例添加', async function () {
            // 第一次添加
            await tokenA.connect(user1).approve(await swap.getAddress(), ethers.parseEther('100'));
            await tokenB.connect(user1).approve(await swap.getAddress(), ethers.parseEther('200'));
            await swap.connect(user1).addLiquidity(ethers.parseEther('100'), ethers.parseEther('200'));
            
            // 第二次添加（比例相同）
            await tokenA.connect(user2).approve(await swap.getAddress(), ethers.parseEther('50'));
            await tokenB.connect(user2).approve(await swap.getAddress(), ethers.parseEther('100'));
            await swap.connect(user2).addLiquidity(ethers.parseEther('50'), ethers.parseEther('100'));
            
            // 比例相同，获得一半流动性
            const user2Liquidity = await swap.liquidity(user2.address);
            expect(user2Liquidity).to.equal(ethers.parseEther('100').mul(50).div(100));
        });
        
        it('添加流动性触发事件', async function () {
            const amountA = ethers.parseEther('100');
            const amountB = ethers.parseEther('200');
            
            await tokenA.connect(user1).approve(await swap.getAddress(), amountA);
            await tokenB.connect(user1).approve(await swap.getAddress(), amountB);
            
            await expect(swap.connect(user1).addLiquidity(amountA, amountB))
                .to.emit(swap, 'LiquidityAdded')
                .withArgs(user1.address, amountA, amountB, ethers.parseEther('200'));
        });
    });
    
    describe('移除流动性', function () {
        beforeEach(async function () {
            await tokenA.connect(user1).approve(await swap.getAddress(), ethers.parseEther('100'));
            await tokenB.connect(user1).approve(await swap.getAddress(), ethers.parseEther('200'));
            await swap.connect(user1).addLiquidity(ethers.parseEther('100'), ethers.parseEther('200'));
        });
        
        it('可以移除流动性', async function () {
            const liquidity = await swap.liquidity(user1.address);
            
            await swap.connect(user1).removeLiquidity(liquidity);
            
            expect(await swap.liquidity(user1.address)).to.equal(0);
        });
        
        it('移除流动性获得代币', async function () {
            const liquidity = await swap.liquidity(user1.address);
            
            const balanceABefore = await tokenA.balanceOf(user1.address);
            const balanceBBefore = await tokenB.balanceOf(user1.address);
            
            await swap.connect(user1).removeLiquidity(liquidity);
            
            const balanceAAfter = await tokenA.balanceOf(user1.address);
            const balanceBAfter = await tokenB.balanceOf(user1.address);
            
            expect(balanceAAfter - balanceABefore).to.equal(ethers.parseEther('100'));
            expect(balanceBAfter - balanceBBefore).to.equal(ethers.parseEther('200'));
        });
        
        it('移除流动性触发事件', async function () {
            const liquidity = await swap.liquidity(user1.address);
            
            await expect(swap.connect(user1).removeLiquidity(liquidity))
                .to.emit(swap, 'LiquidityRemoved')
                .withArgs(user1.address, ethers.parseEther('100'), ethers.parseEther('200'), liquidity);
        });
    });
    
    describe('代币交换', function () {
        beforeEach(async function () {
            // 添加初始流动性
            await tokenA.connect(owner).approve(await swap.getAddress(), ethers.parseEther('1000'));
            await tokenB.connect(owner).approve(await swap.getAddress(), ethers.parseEther('2000'));
            await swap.connect(owner).addLiquidity(ethers.parseEther('1000'), ethers.parseEther('2000'));
        });
        
        it('可以交换 TokenA 为 TokenB', async function () {
            const amountIn = ethers.parseEther('10');
            const minAmountOut = ethers.parseEther('19'); // 期望获得约 19.8 TKb
            
            await tokenA.connect(user1).approve(await swap.getAddress(), amountIn);
            
            const balanceBefore = await tokenB.balanceOf(user1.address);
            
            await swap.connect(user1).swap(await tokenA.getAddress(), amountIn, minAmountOut);
            
            const balanceAfter = await tokenB.balanceOf(user1.address);
            expect(balanceAfter).to.be.gt(balanceBefore);
        });
        
        it('交换后储备更新', async function () {
            const amountIn = ethers.parseEther('10');
            
            const reserveABefore = await swap.reserveA();
            await tokenA.connect(user1).approve(await swap.getAddress(), amountIn);
            await swap.connect(user1).swap(await tokenA.getAddress(), amountIn, 0);
            const reserveAAfter = await swap.reserveA();
            
            expect(reserveAAfter).to.equal(reserveABefore + amountIn);
        });
        
        it('滑点保护', async function () {
            const amountIn = ethers.parseEther('10');
            const minAmountOut = ethers.parseEther('100'); // 不合理的期望
            
            await tokenA.connect(user1).approve(await swap.getAddress(), amountIn);
            
            await expect(
                swap.connect(user1).swap(await tokenA.getAddress(), amountIn, minAmountOut)
            ).to.be.revertedWithCustomError(swap, 'InsufficientOutputAmount');
        });
        
        it('交换触发事件', async function () {
            const amountIn = ethers.parseEther('10');
            
            await tokenA.connect(user1).approve(await swap.getAddress(), amountIn);
            
            await expect(swap.connect(user1).swap(await tokenA.getAddress(), amountIn, 0))
                .to.emit(swap, 'TokenSwapped');
        });
    });
    
    describe('价格计算', function () {
        beforeEach(async function () {
            await tokenA.connect(owner).approve(await swap.getAddress(), ethers.parseEther('1000'));
            await tokenB.connect(owner).approve(await swap.getAddress(), ethers.parseEther('2000'));
            await swap.connect(owner).addLiquidity(ethers.parseEther('1000'), ethers.parseEther('2000'));
        });
        
        it('可以获取当前价格', async function () {
            const [priceA, priceB] = await swap.getPrice();
            
            // 1 TKA = 2 TKB
            expect(priceA).to.equal(ethers.parseEther('2'));
            // 1 TKB = 0.5 TKA
            expect(priceB).to.equal(ethers.parseEther('0.5'));
        });
        
        it('可以计算输出数量', async function () {
            const amountIn = ethers.parseEther('10');
            const reserveA = await swap.reserveA();
            const reserveB = await swap.reserveB();
            
            const amountOut = await swap.getAmountOut(amountIn, reserveA, reserveB);
            
            // 10 TKA 应该换出约 19.8 TKB（扣除手续费）
            expect(amountOut).to.be.closeTo(
                ethers.parseEther('19.8'),
                ethers.parseEther('0.1')
            );
        });
        
        it('可以计算所需输入数量', async function () {
            const amountOut = ethers.parseEther('20');
            const reserveA = await swap.reserveA();
            const reserveB = await swap.reserveB();
            
            const amountIn = await swap.getAmountIn(amountOut, reserveA, reserveB);
            
            // 获得 20 TKB 需要约 10.1 TKA
            expect(amountIn).to.be.closeTo(
                ethers.parseEther('10.1'),
                ethers.parseEther('0.1')
            );
        });
        
        it('可以计算添加流动性需要的配对数量', async function () {
            const amountA = ethers.parseEther('100');
            const amountB = await swap.quote(amountA);
            
            // 100 TKA 需要 200 TKB（保持 1:2 比例）
            expect(amountB).to.equal(ethers.parseEther('200'));
        });
    });
    
    describe('查询功能', function () {
        beforeEach(async function () {
            await tokenA.connect(owner).approve(await swap.getAddress(), ethers.parseEther('1000'));
            await tokenB.connect(owner).approve(await swap.getAddress(), ethers.parseEther('2000'));
            await swap.connect(owner).addLiquidity(ethers.parseEther('1000'), ethers.parseEther('2000'));
        });
        
        it('可以获取池子信息', async function () {
            const info = await swap.getPoolInfo();
            
            expect(info.reserveA_).to.equal(ethers.parseEther('1000'));
            expect(info.reserveB_).to.equal(ethers.parseEther('2000'));
        });
        
        it('可以获取流动性价值', async function () {
            const [amountA, amountB] = await swap.getLiquidityValue(owner.address);
            
            expect(amountA).to.equal(ethers.parseEther('1000'));
            expect(amountB).to.equal(ethers.parseEther('2000'));
        });
    });
});
