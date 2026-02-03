const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('LearningNFT', function () {
    let nft;
    let owner;
    let addr1;
    let addr2;
    let addrs;
    
    const NFT_NAME = 'Learning NFT';
    const NFT_SYMBOL = 'LNFT';
    const BASE_URI = 'https://api.example.com/metadata/';
    
    beforeEach(async function () {
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();
        
        const LearningNFT = await ethers.getContractFactory('LearningNFT');
        nft = await LearningNFT.deploy(NFT_NAME, NFT_SYMBOL, BASE_URI);
        await nft.waitForDeployment();
    });
    
    describe('部署', function () {
        it('应该正确设置名称', async function () {
            expect(await nft.name()).to.equal(NFT_NAME);
        });
        
        it('应该正确设置符号', async function () {
            expect(await nft.symbol()).to.equal(NFT_SYMBOL);
        });
        
        it('应该正确设置基础 URI', async function () {
            expect(await nft.baseURI()).to.equal(BASE_URI);
        });
        
        it('初始铸造应该关闭', async function () {
            expect(await nft.mintingEnabled()).to.be.false;
        });
        
        it('初始为白名单模式', async function () {
            expect(await nft.whitelistOnly()).to.be.true;
        });
    });
    
    describe('白名单管理', function () {
        it('所有者可以添加白名单', async function () {
            await nft.addToWhitelist([addr1.address]);
            expect(await nft.whitelist(addr1.address)).to.be.true;
        });
        
        it('所有者可以移除白名单', async function () {
            await nft.addToWhitelist([addr1.address]);
            await nft.removeFromWhitelist([addr1.address]);
            expect(await nft.whitelist(addr1.address)).to.be.false;
        });
        
        it('非所有者不能添加白名单', async function () {
            await expect(
                nft.connect(addr1).addToWhitelist([addr2.address])
            ).to.be.revertedWithCustomError(nft, 'OwnableUnauthorizedAccount');
        });
    });
    
    describe('铸造', function () {
        beforeEach(async function () {
            // 开启铸造并添加白名单
            await nft.toggleMinting();
            await nft.addToWhitelist([addr1.address]);
        });
        
        it('白名单用户可以铸造', async function () {
            const mintPrice = await nft.mintPrice();
            await nft.connect(addr1).mint(1, { value: mintPrice });
            
            expect(await nft.balanceOf(addr1.address)).to.equal(1);
            expect(await nft.ownerOf(1)).to.equal(addr1.address);
        });
        
        it('非白名单用户不能铸造（白名单模式）', async function () {
            const mintPrice = await nft.mintPrice();
            
            await expect(
                nft.connect(addr2).mint(1, { value: mintPrice })
            ).to.be.revertedWithCustomError(nft, 'NotWhitelisted');
        });
        
        it('关闭白名单模式后任何人可以铸造', async function () {
            await nft.toggleWhitelistMode();
            
            const mintPrice = await nft.mintPrice();
            await nft.connect(addr2).mint(1, { value: mintPrice });
            
            expect(await nft.balanceOf(addr2.address)).to.equal(1);
        });
        
        it('铸造需要支付正确价格', async function () {
            const mintPrice = await nft.mintPrice();
            
            await expect(
                nft.connect(addr1).mint(1, { value: mintPrice - BigInt(1) })
            ).to.be.revertedWithCustomError(nft, 'InsufficientPayment');
        });
        
        it('不能超过钱包铸造限制', async function () {
            const maxPerWallet = await nft.maxPerWallet();
            const mintPrice = await nft.mintPrice();
            const totalCost = mintPrice * maxPerWallet;
            
            // 铸造到上限
            await nft.connect(addr1).mint(Number(maxPerWallet), { value: totalCost });
            
            // 再铸造应该失败
            await expect(
                nft.connect(addr1).mint(1, { value: mintPrice })
            ).to.be.revertedWithCustomError(nft, 'ExceedsWalletLimit');
        });
        
        it('铸造时触发事件', async function () {
            const mintPrice = await nft.mintPrice();
            
            await expect(nft.connect(addr1).mint(1, { value: mintPrice }))
                .to.emit(nft, 'NFTMinted')
                .withArgs(addr1.address, 1, mintPrice, BASE_URI + '1');
        });
        
        it('可以批量铸造多个', async function () {
            const mintPrice = await nft.mintPrice();
            const quantity = 3;
            
            await nft.connect(addr1).mint(quantity, { value: mintPrice * BigInt(quantity) });
            
            expect(await nft.balanceOf(addr1.address)).to.equal(quantity);
            expect(await nft.ownerOf(1)).to.equal(addr1.address);
            expect(await nft.ownerOf(2)).to.equal(addr1.address);
            expect(await nft.ownerOf(3)).to.equal(addr1.address);
        });
    });
    
    describe('免费铸造（仅所有者）', function () {
        it('所有者可以免费铸造', async function () {
            await nft.freeMint(addr1.address, 1);
            expect(await nft.balanceOf(addr1.address)).to.equal(1);
        });
        
        it('非所有者不能免费铸造', async function () {
            await expect(
                nft.connect(addr1).freeMint(addr2.address, 1)
            ).to.be.revertedWithCustomError(nft, 'OwnableUnauthorizedAccount');
        });
    });
    
    describe('转账', function () {
        beforeEach(async function () {
            await nft.toggleMinting();
            await nft.addToWhitelist([addr1.address]);
            const mintPrice = await nft.mintPrice();
            await nft.connect(addr1).mint(1, { value: mintPrice });
        });
        
        it('所有者可以转账 NFT', async function () {
            await nft.connect(addr1).transferFrom(addr1.address, addr2.address, 1);
            expect(await nft.ownerOf(1)).to.equal(addr2.address);
        });
        
        it('转账后余额正确更新', async function () {
            await nft.connect(addr1).transferFrom(addr1.address, addr2.address, 1);
            expect(await nft.balanceOf(addr1.address)).to.equal(0);
            expect(await nft.balanceOf(addr2.address)).to.equal(1);
        });
    });
    
    describe('查询功能', function () {
        beforeEach(async function () {
            await nft.toggleMinting();
            await nft.addToWhitelist([addr1.address]);
            const mintPrice = await nft.mintPrice();
            await nft.connect(addr1).mint(3, { value: mintPrice * BigInt(3) });
        });
        
        it('可以获取用户的 NFT 列表', async function () {
            const tokens = await nft.getTokensOfOwner(addr1.address);
            expect(tokens.length).to.equal(3);
            expect(tokens[0]).to.equal(1);
            expect(tokens[1]).to.equal(2);
            expect(tokens[2]).to.equal(3);
        });
        
        it('可以获取合约信息', async function () {
            const info = await nft.getContractInfo();
            expect(info.totalMinted).to.equal(3);
            expect(info.maxSupply).to.equal(10000);
        });
    });
    
    describe('提款', function () {
        it('所有者可以提取合约余额', async function () {
            await nft.toggleMinting();
            await nft.addToWhitelist([addr1.address]);
            
            const mintPrice = await nft.mintPrice();
            await nft.connect(addr1).mint(1, { value: mintPrice });
            
            const initialBalance = await ethers.provider.getBalance(owner.address);
            
            await nft.withdraw();
            
            // 检查余额增加（考虑 gas 费）
            const finalBalance = await ethers.provider.getBalance(owner.address);
            expect(finalBalance).to.be.gt(initialBalance);
        });
    });
});
