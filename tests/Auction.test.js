const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('EnglishAuction', function () {
    let auction;
    let nft;
    let owner, bidder1, bidder2, bidder3;
    
    const STARTING_PRICE = ethers.parseEther('0.1');
    const DURATION = 7 * 24 * 60 * 60; // 7 天
    
    beforeEach(async function () {
        [owner, bidder1, bidder2, bidder3] = await ethers.getSigners();
        
        // 部署 NFT
        const LearningNFT = await ethers.getContractFactory('LearningNFT');
        nft = await LearningNFT.deploy('Test NFT', 'TNFT', 'https://api.example.com/');
        await nft.waitForDeployment();
        
        // 铸造 NFT
        await nft.toggleMinting();
        await nft.addToWhitelist([owner.address]);
        await nft.mint(1, { value: await nft.mintPrice() });
        
        // 部署拍卖合约
        const EnglishAuction = await ethers.getContractFactory('EnglishAuction');
        await nft.approve(await nft.getAddress(), 1);
        auction = await EnglishAuction.deploy(
            await nft.getAddress(),
            1,
            STARTING_PRICE,
            DURATION
        );
        await auction.waitForDeployment();
    });
    
    describe('部署', function () {
        it('应该正确设置 NFT', async function () {
            expect(await auction.nftContract()).to.equal(await nft.getAddress());
            expect(await auction.nftTokenId()).to.equal(1);
        });
        
        it('应该正确设置起拍价', async function () {
            expect(await auction.startingPrice()).to.equal(STARTING_PRICE);
        });
        
        it('NFT 应该转移到拍卖合约', async function () {
            expect(await nft.ownerOf(1)).to.equal(await auction.getAddress());
        });
    });
    
    describe('出价', function () {
        it('可以出价高于起拍价', async function () {
            await auction.connect(bidder1).bid({ value: ethers.parseEther('0.2') });
            
            expect(await auction.highestBidder()).to.equal(bidder1.address);
            expect(await auction.highestBid()).to.equal(ethers.parseEther('0.2'));
        });
        
        it('出价必须高于当前最高价', async function () {
            await auction.connect(bidder1).bid({ value: ethers.parseEther('0.2') });
            
            await expect(
                auction.connect(bidder2).bid({ value: ethers.parseEther('0.15') })
            ).to.be.revertedWithCustomError(auction, 'BidTooLow');
        });
        
        it('出价触发事件', async function () {
            await expect(auction.connect(bidder1).bid({ value: ethers.parseEther('0.2') }))
                .to.emit(auction, 'BidPlaced')
                .withArgs(bidder1.address, ethers.parseEther('0.2'));
        });
        
        it('前一个出价者可以取回资金', async function () {
            await auction.connect(bidder1).bid({ value: ethers.parseEther('0.2') });
            await auction.connect(bidder2).bid({ value: ethers.parseEther('0.3') });
            
            const balanceBefore = await ethers.provider.getBalance(bidder1.address);
            await auction.connect(bidder1).withdraw();
            const balanceAfter = await ethers.provider.getBalance(bidder1.address);
            
            expect(balanceAfter).to.be.gt(balanceBefore);
        });
    });
    
    describe('结束拍卖', function () {
        beforeEach(async function () {
            await auction.connect(bidder1).bid({ value: ethers.parseEther('0.2') });
        });
        
        it('时间到后可以结束', async function () {
            await ethers.provider.send('evm_increaseTime', [DURATION + 1]);
            await ethers.provider.send('evm_mine');
            
            await auction.endAuction();
            
            expect(await auction.ended()).to.be.true;
        });
        
        it('赢家获得 NFT', async function () {
            await ethers.provider.send('evm_increaseTime', [DURATION + 1]);
            await ethers.provider.send('evm_mine');
            
            await auction.endAuction();
            
            expect(await nft.ownerOf(1)).to.equal(bidder1.address);
        });
        
        it('卖家获得 ETH', async function () {
            const sellerBalanceBefore = await ethers.provider.getBalance(owner.address);
            
            await ethers.provider.send('evm_increaseTime', [DURATION + 1]);
            await ethers.provider.send('evm_mine');
            
            await auction.endAuction();
            
            const sellerBalanceAfter = await ethers.provider.getBalance(owner.address);
            expect(sellerBalanceAfter).to.be.gt(sellerBalanceBefore);
        });
    });
});
