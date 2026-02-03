const { ethers } = require('hardhat');

/**
 * @dev 部署脚本 - 学习 Hardhat 部署流程
 * 
 * 使用方法：
 * npx hardhat run scripts/deploy.js --network localhost
 */
async function main() {
    console.log('🚀 开始部署合约...\n');
    
    // 获取部署者账户
    const [deployer] = await ethers.getSigners();
    console.log('👤 部署者地址:', deployer.address);
    console.log('💰 账户余额:', (await deployer.provider.getBalance(deployer.address)).toString(), 'wei\n');
    
    // 部署 SimpleStorage
    console.log('📦 部署 SimpleStorage...');
    const SimpleStorage = await ethers.getContractFactory('SimpleStorage');
    const simpleStorage = await SimpleStorage.deploy();
    await simpleStorage.waitForDeployment();
    
    const simpleStorageAddress = await simpleStorage.getAddress();
    console.log('✅ SimpleStorage 部署地址:', simpleStorageAddress);
    
    // 部署 Counter
    console.log('\n📦 部署 Counter...');
    const Counter = await ethers.getContractFactory('Counter');
    const counter = await Counter.deploy();
    await counter.waitForDeployment();
    
    const counterAddress = await counter.getAddress();
    console.log('✅ Counter 部署地址:', counterAddress);
    
    // 保存部署信息
    console.log('\n📝 部署信息摘要:');
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    console.log('网络:', network.name || 'unknown');
    console.log('SimpleStorage:', simpleStorageAddress);
    console.log('Counter:', counterAddress);
    console.log('部署者:', deployer.address);
    console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
}

// 错误处理
main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error('❌ 部署失败:', error);
        process.exit(1);
    });
