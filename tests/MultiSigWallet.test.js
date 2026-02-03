const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('MultiSigWallet', function () {
    let wallet;
    let owner1, owner2, owner3, nonOwner;
    
    beforeEach(async function () {
        [owner1, owner2, owner3, nonOwner] = await ethers.getSigners();
        
        const MultiSigWallet = await ethers.getContractFactory('MultiSigWallet');
        wallet = await MultiSigWallet.deploy(
            [owner1.address, owner2.address, owner3.address],
            2  // 需要 2/3 确认
        );
        await wallet.waitForDeployment();
        
        // 存入一些 ETH
        await owner1.sendTransaction({
            to: await wallet.getAddress(),
            value: ethers.parseEther('10')
        });
    });
    
    describe('部署', function () {
        it('应该正确设置签名者', async function () {
            const owners = await wallet.getOwners();
            expect(owners).to.have.lengthOf(3);
            expect(owners[0]).to.equal(owner1.address);
            expect(owners[1]).to.equal(owner2.address);
            expect(owners[2]).to.equal(owner3.address);
        });
        
        it('应该正确设置所需确认数', async function () {
            expect(await wallet.required()).to.equal(2);
        });
        
        it('所有签名者都被标记', async function () {
            expect(await wallet.isOwner(owner1.address)).to.be.true;
            expect(await wallet.isOwner(owner2.address)).to.be.true;
            expect(await wallet.isOwner(owner3.address)).to.be.true;
            expect(await wallet.isOwner(nonOwner.address)).to.be.false;
        });
    });
    
    describe('提交交易', function () {
        it('签名者可以提交交易', async function () {
            await wallet.connect(owner1).submitTransaction(
                nonOwner.address,
                ethers.parseEther('1'),
                '0x'
            );
            
            expect(await wallet.getTransactionCount()).to.equal(1);
        });
        
        it('非签名者不能提交交易', async function () {
            await expect(
                wallet.connect(nonOwner).submitTransaction(
                    nonOwner.address,
                    ethers.parseEther('1'),
                    '0x'
                )
            ).to.be.revertedWith('Not owner');
        });
        
        it('提交交易触发事件', async function () {
            await expect(
                wallet.connect(owner1).submitTransaction(
                    nonOwner.address,
                    ethers.parseEther('1'),
                    '0x'
                )
            )
                .to.emit(wallet, 'TransactionSubmitted')
                .withArgs(0, nonOwner.address, ethers.parseEther('1'), '0x');
        });
    });
    
    describe('确认交易', function () {
        beforeEach(async function () {
            await wallet.connect(owner1).submitTransaction(
                nonOwner.address,
                ethers.parseEther('1'),
                '0x'
            );
        });
        
        it('签名者可以确认交易', async function () {
            await wallet.connect(owner2).confirmTransaction(0);
            
            const tx = await wallet.getTransaction(0);
            expect(tx.confirmations).to.equal(1);
        });
        
        it('不能重复确认', async function () {
            await wallet.connect(owner2).confirmTransaction(0);
            
            await expect(
                wallet.connect(owner2).confirmTransaction(0)
            ).to.be.revertedWith('Transaction already confirmed');
        });
        
        it('确认时触发事件', async function () {
            await expect(wallet.connect(owner2).confirmTransaction(0))
                .to.emit(wallet, 'TransactionConfirmed')
                .withArgs(0, owner2.address);
        });
    });
    
    describe('执行交易', function () {
        beforeEach(async function () {
            await wallet.connect(owner1).submitTransaction(
                nonOwner.address,
                ethers.parseEther('1'),
                '0x'
            );
        });
        
        it('确认数达标后可以执行', async function () {
            await wallet.connect(owner2).confirmTransaction(0);
            
            const initialBalance = await ethers.provider.getBalance(nonOwner.address);
            
            await wallet.connect(owner1).executeTransaction(0);
            
            const finalBalance = await ethers.provider.getBalance(nonOwner.address);
            expect(finalBalance - initialBalance).to.equal(ethers.parseEther('1'));
        });
        
        it('执行后标记为已执行', async function () {
            await wallet.connect(owner2).confirmTransaction(0);
            await wallet.connect(owner1).executeTransaction(0);
            
            const tx = await wallet.getTransaction(0);
            expect(tx.executed).to.be.true;
        });
        
        it('不能重复执行', async function () {
            await wallet.connect(owner2).confirmTransaction(0);
            await wallet.connect(owner1).executeTransaction(0);
            
            await expect(
                wallet.connect(owner1).executeTransaction(0)
            ).to.be.revertedWith('Transaction already executed');
        });
        
        it('确认数不足不能执行', async function () {
            await expect(
                wallet.connect(owner1).executeTransaction(0)
            ).to.be.revertedWith('Not enough confirmations');
        });
        
        it('执行时触发事件', async function () {
            await wallet.connect(owner2).confirmTransaction(0);
            
            await expect(wallet.connect(owner1).executeTransaction(0))
                .to.emit(wallet, 'TransactionExecuted')
                .withArgs(0);
        });
    });
    
    describe('撤销确认', function () {
        beforeEach(async function () {
            await wallet.connect(owner1).submitTransaction(
                nonOwner.address,
                ethers.parseEther('1'),
                '0x'
            );
            await wallet.connect(owner2).confirmTransaction(0);
        });
        
        it('签名者可以撤销确认', async function () {
            await wallet.connect(owner2).revokeConfirmation(0);
            
            const tx = await wallet.getTransaction(0);
            expect(tx.confirmations).to.equal(0);
        });
        
        it('撤销后不能执行', async function () {
            await wallet.connect(owner2).revokeConfirmation(0);
            
            await expect(
                wallet.connect(owner1).executeTransaction(0)
            ).to.be.revertedWith('Not enough confirmations');
        });
    });
    
    describe('批量操作', function () {
        beforeEach(async function () {
            // 提交 3 个交易
            for (let i = 0; i < 3; i++) {
                await wallet.connect(owner1).submitTransaction(
                    nonOwner.address,
                    ethers.parseEther('0.1'),
                    '0x'
                );
            }
        });
        
        it('可以批量确认', async function () {
            await wallet.connect(owner2).confirmMultiple([0, 1, 2]);
            
            for (let i = 0; i < 3; i++) {
                const tx = await wallet.getTransaction(i);
                expect(tx.confirmations).to.equal(1);
            }
        });
    });
    
    describe('接收 ETH', function () {
        it('可以直接接收 ETH', async function () {
            const initialBalance = await wallet.getBalance();
            
            await owner1.sendTransaction({
                to: await wallet.getAddress(),
                value: ethers.parseEther('5')
            });
            
            expect(await wallet.getBalance()).to.equal(
                initialBalance + ethers.parseEther('5')
            );
        });
        
        it('接收 ETH 触发事件', async function () {
            await expect(
                owner1.sendTransaction({
                    to: await wallet.getAddress(),
                    value: ethers.parseEther('1')
                })
            )
                .to.emit(wallet, 'Deposit')
                .withArgs(owner1.address, ethers.parseEther('1'), ethers.parseEther('11'));
        });
    });
});
