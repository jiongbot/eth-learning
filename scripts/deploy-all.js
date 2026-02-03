const { ethers } = require('hardhat');
const fs = require('fs');
const path = require('path');

/**
 * @dev 部署脚本 - 部署所有合约
 * 
 * 使用方法：
 * npx hardhat run scripts/deploy-all.js --network localhost
 */

async function main() {
    console.log('🚀 开始部署所有合约...\n');
    
    const [deployer] = await ethers.getSigners();
    console.log('👤 部署者:', deployer.address);
    console.log('💰 余额:', ethers.formatEther(await deployer.provider.getBalance(deployer.address)), 'ETH\n');
    
    const deployments = {};
    
    // ==================== 基础合约 ====================
    console.log('📦 部署基础合约...');
    
    const SimpleStorage = await ethers.getContractFactory('SimpleStorage');
    const simpleStorage = await SimpleStorage.deploy();
    await simpleStorage.waitForDeployment();
    deployments.SimpleStorage = await simpleStorage.getAddress();
    console.log('  ✅ SimpleStorage:', deployments.SimpleStorage);
    
    const Counter = await ethers.getContractFactory('Counter');
    const counter = await Counter.deploy();
    await counter.waitForDeployment();
    deployments.Counter = await counter.getAddress();
    console.log('  ✅ Counter:', deployments.Counter);
    
    // ==================== ERC20 代币 ====================
    console.log('\n📦 部署 ERC20 代币...');
    
    const LearningToken = await ethers.getContractFactory('LearningToken');
    const token = await LearningToken.deploy('Learning Token', 'LEARN', ethers.parseEther('10000000'));
    await token.waitForDeployment();
    deployments.LearningToken = await token.getAddress();
    console.log('  ✅ LearningToken:', deployments.LearningToken);
    
    // ==================== ERC721 NFT ====================
    console.log('\n📦 部署 ERC721 NFT...');
    
    const LearningNFT = await ethers.getContractFactory('LearningNFT');
    const nft = await LearningNFT.deploy('Learning NFT', 'LNFT', 'https://api.example.com/metadata/');
    await nft.waitForDeployment();
    deployments.LearningNFT = await nft.getAddress();
    console.log('  ✅ LearningNFT:', deployments.LearningNFT);
    
    // ==================== DeFi 合约 ====================
    console.log('\n📦 部署 DeFi 合约...');
    
    const StakingPool = await ethers.getContractFactory('StakingPool');
    const staking = await StakingPool.deploy();
    await staking.waitForDeployment();
    deployments.StakingPool = await staking.getAddress();
    console.log('  ✅ StakingPool:', deployments.StakingPool);
    
    const TokenSwap = await ethers.getContractFactory('TokenSwap');
    const tokenSwap = await TokenSwap.deploy(deployments.LearningToken, deployments.LearningToken); // 临时
    await tokenSwap.waitForDeployment();
    deployments.TokenSwap = await tokenSwap.getAddress();
    console.log('  ✅ TokenSwap:', deployments.TokenSwap);
    
    // 重新部署 TokenSwap 使用正确的代币对
    const tokenA = await LearningToken.deploy('Token A', 'TKA', ethers.parseEther('1000000'));
    await tokenA.waitForDeployment();
    const tokenB = await LearningToken.deploy('Token B', 'TKB', ethers.parseEther('1000000'));
    await tokenB.waitForDeployment();
    
    const tokenSwapReal = await TokenSwap.deploy(await tokenA.getAddress(), await tokenB.getAddress());
    await tokenSwapReal.waitForDeployment();
    deployments.TokenSwap = await tokenSwapReal.getAddress();
    deployments.TokenA = await tokenA.getAddress();
    deployments.TokenB = await tokenB.getAddress();
    console.log('  ✅ TokenSwap (with real tokens):', deployments.TokenSwap);
    
    // ==================== 多签钱包 ====================
    console.log('\n📦 部署多签钱包...');
    
    const MultiSigWallet = await ethers.getContractFactory('MultiSigWallet');
    const signers = [deployer.address, (await ethers.getSigners())[1].address, (await ethers.getSigners())[2].address];
    const multiSig = await MultiSigWallet.deploy(signers, 2);
    await multiSig.waitForDeployment();
    deployments.MultiSigWallet = await multiSig.getAddress();
    console.log('  ✅ MultiSigWallet:', deployments.MultiSigWallet);
    
    // ==================== DAO ====================
    console.log('\n📦 部署 DAO...');
    
    const DAO = await ethers.getContractFactory('DAO');
    const dao = await DAO.deploy(deployments.LearningToken, deployments.MultiSigWallet);
    await dao.waitForDeployment();
    deployments.DAO = await dao.getAddress();
    console.log('  ✅ DAO:', deployments.DAO);
    
    // ==================== 拍卖合约 ====================
    console.log('\n📦 部署拍卖合约...');
    
    const Auction = await ethers.getContractFactory('EnglishAuction');
    // 需要先铸造 NFT
    await nft.toggleMinting();
    await nft.addToWhitelist([deployer.address]);
    await nft.mint(1, { value: await nft.mintPrice() });
    await nft.approve(deployer.address, 1);
    
    const englishAuction = await Auction.deploy(
        deployments.LearningNFT,
        1,
        ethers.parseEther('0.1'),
        7 * 24 * 60 * 60  // 7 天
    );
    await englishAuction.waitForDeployment();
    deployments.EnglishAuction = await englishAuction.getAddress();
    console.log('  ✅ EnglishAuction:', deployments.EnglishAuction);
    
    // ==================== 闪电贷 ====================
    console.log('\n📦 部署闪电贷...');
    
    const FlashLoan = await ethers.getContractFactory('FlashLoan');
    const flashLoan = await FlashLoan.deploy();
    await flashLoan.waitForDeployment();
    deployments.FlashLoan = await flashLoan.getAddress();
    console.log('  ✅ FlashLoan:', deployments.FlashLoan);
    
    // 存入 ETH 到闪电贷池
    await deployer.sendTransaction({
        to: deployments.FlashLoan,
        value: ethers.parseEther('100')
    });
    console.log('  💰 存入 100 ETH 到闪电贷池');
    
    // ==================== 代理合约 ====================
    console.log('\n📦 部署代理合约...');
    
    const LogicV1 = await ethers.getContractFactory('LogicV1');
    const logicV1 = await LogicV1.deploy();
    await logicV1.waitForDeployment();
    
    const Proxy = await ethers.getContractFactory('Proxy');
    const proxy = await Proxy.deploy(await logicV1.getAddress());
    await proxy.waitForDeployment();
    deployments.LogicV1 = await logicV1.getAddress();
    deployments.Proxy = await proxy.getAddress();
    console.log('  ✅ LogicV1:', deployments.LogicV1);
    console.log('  ✅ Proxy:', deployments.Proxy);
    
    // ==================== 保存部署信息 ====================
    console.log('\n💾 保存部署信息...');
    
    const deploymentInfo = {
        network: network.name || 'unknown',
        chainId: (await deployer.provider.getNetwork()).chainId.toString(),
        deployer: deployer.address,
        timestamp: new Date().toISOString(),
        contracts: deployments
    };
    
    const deploymentsDir = path.join(__dirname, '..', 'deployments');
    if (!fs.existsSync(deploymentsDir)) {
        fs.mkdirSync(deploymentsDir);
    }
    
    const fileName = `${network.name || 'localhost'}-${new Date().toISOString().split('T')[0]}.json`;
    fs.writeFileSync(
        path.join(deploymentsDir, fileName),
        JSON.stringify(deploymentInfo, null, 2)
    );
    
    // 同时保存为 latest.json
    fs.writeFileSync(
        path.join(deploymentsDir, 'latest.json'),
        JSON.stringify(deploymentInfo, null, 2)
    );
    
    console.log(`  ✅ 已保存到 deployments/${fileName}`);
    console.log('  ✅ 已保存到 deployments/latest.json');
    
    // ==================== 总结 ====================
    console.log('\n✨ 部署完成！');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    console.log('部署合约列表:');
    for (const [name, address] of Object.entries(deployments)) {
        console.log(`  ${name}: ${address}`);
    }
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error('❌ 部署失败:', error);
        process.exit(1);
    });
