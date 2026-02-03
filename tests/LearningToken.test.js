const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('LearningToken', function () {
    let token;
    let owner;
    let addr1;
    let addr2;
    
    const TOKEN_NAME = 'Learning Token';
    const TOKEN_SYMBOL = 'LEARN';
    const INITIAL_SUPPLY = ethers.parseEther('1000000'); // 100万
    
    beforeEach(async function () {
        [owner, addr1, addr2] = await ethers.getSigners();
        
        const LearningToken = await ethers.getContractFactory('LearningToken');
        token = await LearningToken.deploy(TOKEN_NAME, TOKEN_SYMBOL, INITIAL_SUPPLY);
        await token.waitForDeployment();
    });
    
    describe('部署', function () {
        it('应该正确设置代币名称', async function () {
            expect(await token.name()).to.equal(TOKEN_NAME);
        });
        
        it('应该正确设置代币符号', async function () {
            expect(await token.symbol()).to.equal(TOKEN_SYMBOL);
        });
        
        it('应该正确设置精度', async function () {
            expect(await token.decimals()).to.equal(18);
        });
        
        it('应该将初始供应量分配给部署者', async function () {
            expect(await token.balanceOf(owner.address)).to.equal(INITIAL_SUPPLY);
        });
        
        it('部署者应该是所有者', async function () {
            expect(await token.owner()).to.equal(owner.address);
        });
    });
    
    describe('铸造', function () {
        it('所有者可以铸造新代币', async function () {
            const mintAmount = ethers.parseEther('1000');
            await token.mint(addr1.address, mintAmount);
            
            expect(await token.balanceOf(addr1.address)).to.equal(mintAmount);
        });
        
        it('非所有者不能铸造', async function () {
            const mintAmount = ethers.parseEther('1000');
            await expect(
                token.connect(addr1).mint(addr2.address, mintAmount)
            ).to.be.revertedWithCustomError(token, 'OwnableUnauthorizedAccount');
        });
        
        it('不能超过单次铸造上限', async function () {
            const mintCap = await token.MINT_CAP();
            const overMint = mintCap + BigInt(1);
            
            await expect(
                token.mint(addr1.address, overMint)
            ).to.be.revertedWithCustomError(token, 'ExceedsMintCap');
        });
        
        it('不能超过最大供应量', async function () {
            const maxSupply = await token.MAX_SUPPLY();
            const currentSupply = await token.totalSupply();
            const remaining = maxSupply - currentSupply;
            
            // 尝试铸造超过剩余量
            await expect(
                token.mint(addr1.address, remaining + BigInt(1))
            ).to.be.revertedWithCustomError(token, 'ExceedsMaxSupply');
        });
        
        it('铸造时触发事件', async function () {
            const mintAmount = ethers.parseEther('1000');
            
            await expect(token.mint(addr1.address, mintAmount))
                .to.emit(token, 'TokensMinted')
                .withArgs(addr1.address, mintAmount, owner.address);
        });
    });
    
    describe('批量铸造', function () {
        it('可以批量铸造给多个地址', async function () {
            const recipients = [addr1.address, addr2.address];
            const amounts = [ethers.parseEther('100'), ethers.parseEther('200')];
            
            await token.batchMint(recipients, amounts);
            
            expect(await token.balanceOf(addr1.address)).to.equal(amounts[0]);
            expect(await token.balanceOf(addr2.address)).to.equal(amounts[1]);
        });
        
        it('数组长度必须匹配', async function () {
            await expect(
                token.batchMint([addr1.address], [100, 200])
            ).to.be.revertedWith('Array length mismatch');
        });
    });
    
    describe('转账', function () {
        it('可以转账代币', async function () {
            const transferAmount = ethers.parseEther('100');
            await token.transfer(addr1.address, transferAmount);
            
            expect(await token.balanceOf(addr1.address)).to.equal(transferAmount);
        });
        
        it('转账时触发 Transfer 事件', async function () {
            const transferAmount = ethers.parseEther('100');
            
            await expect(token.transfer(addr1.address, transferAmount))
                .to.emit(token, 'Transfer')
                .withArgs(owner.address, addr1.address, transferAmount);
        });
    });
    
    describe('销毁', function () {
        it('持有者可以销毁自己的代币', async function () {
            const burnAmount = ethers.parseEther('100');
            const initialBalance = await token.balanceOf(owner.address);
            
            await token.burn(burnAmount);
            
            expect(await token.balanceOf(owner.address)).to.equal(initialBalance - burnAmount);
        });
        
        it('销毁减少总供应量', async function () {
            const burnAmount = ethers.parseEther('100');
            const initialSupply = await token.totalSupply();
            
            await token.burn(burnAmount);
            
            expect(await token.totalSupply()).to.equal(initialSupply - burnAmount);
        });
    });
    
    describe('暂停', function () {
        it('所有者可以暂停合约', async function () {
            await token.pause();
            expect(await token.paused()).to.be.true;
        });
        
        it('暂停后不能转账', async function () {
            await token.pause();
            
            await expect(
                token.transfer(addr1.address, 100)
            ).to.be.revertedWithCustomError(token, 'EnforcedPause');
        });
        
        it('暂停后不能铸造', async function () {
            await token.pause();
            
            await expect(
                token.mint(addr1.address, 100)
            ).to.be.revertedWithCustomError(token, 'EnforcedPause');
        });
        
        it('所有者可以恢复合约', async function () {
            await token.pause();
            await token.unpause();
            
            expect(await token.paused()).to.be.false;
        });
    });
    
    describe('查询功能', function () {
        it('可以获取代币完整信息', async function () {
            const info = await token.getTokenInfo();
            
            expect(info.name_).to.equal(TOKEN_NAME);
            expect(info.symbol_).to.equal(TOKEN_SYMBOL);
            expect(info.decimals_).to.equal(18);
            expect(info.totalSupply_).to.equal(INITIAL_SUPPLY);
        });
    });
});
