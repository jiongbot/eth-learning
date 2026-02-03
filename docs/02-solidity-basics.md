# 02 - Solidity 基础语法

## 文件结构

```solidity
// SPDX-License-Identifier: MIT      // 许可证声明
pragma solidity ^0.8.20;             // 编译器版本

import "@openzeppelin/...";          // 导入依赖

contract MyContract {                 // 合约定义
    // 状态变量
    // 事件
    // 错误
    // 修饰符
    // 构造函数
    // 函数
}
```

## 数据类型

### 值类型

```solidity
// 布尔
bool isActive = true;

// 整数
uint256 positive = 100;      // 无符号整数（推荐）
int256 signed = -100;        // 有符号整数
uint8 small = 255;           // 8 位无符号整数

// 地址
address wallet = 0x123...;
address payable payableWallet = payable(wallet);

// 字节
bytes32 hash = keccak256("hello");
bytes memory dynamic = "hello";

// 枚举
enum Status { Pending, Active, Completed }
Status currentStatus = Status.Pending;
```

### 引用类型

```solidity
// 数组
uint256[] public numbers;                    // 动态数组
uint256[5] public fixedNumbers;              // 固定数组

// 结构体
struct Person {
    string name;
    uint256 age;
    address wallet;
}
Person public person = Person("Alice", 30, address(0));

// 映射
mapping(address => uint256) public balances;
mapping(address => mapping(address => bool)) public approvals;
```

## 变量存储位置

| 位置 | 特性 | 用途 |
|------|------|------|
| `storage` | 永久存储，昂贵 | 状态变量 |
| `memory` | 临时，函数内 | 复杂类型的参数/返回值 |
| `calldata` | 只读，外部函数 | 外部函数的参数 |
| `stack` | 临时，免费 | 简单局部变量 |

```solidity
function example(uint256[] calldata _data) external {
    uint256[] memory temp = _data;  // 复制到 memory
    // 使用 temp
}
```

## 函数

### 函数修饰符

```solidity
function myFunction() [visibility] [mutability] [modifier] [returns] {
    // 函数体
}
```

**可见性：**
- `public` - 内外部都可访问
- `external` - 仅外部（gas 更省）
- `internal` - 仅内部和继承合约
- `private` - 仅当前合约

**可变性：**
- `view` - 读取状态，不修改
- `pure` - 不读不写状态
- 默认 - 可修改状态

```solidity
function getBalance() public view returns (uint256) {
    return address(this).balance;
}

function add(uint256 a, uint256 b) public pure returns (uint256) {
    return a + b;
}

function setValue(uint256 _value) public {  // 修改状态
    value = _value;
}
```

### 函数重载

```solidity
function send(address to) public {}
function send(address to, uint256 amount) public {}  // 参数不同
```

## 控制结构

```solidity
// if-else
if (condition) {
    // ...
} else if (otherCondition) {
    // ...
} else {
    // ...
}

// for 循环
for (uint256 i = 0; i < 10; i++) {
    if (i == 5) continue;
    if (i == 8) break;
}

// while 循环
while (condition) {
    // ...
}

// do-while
do {
    // ...
} while (condition);

// try-catch
try externalContract.someFunction() returns (uint256 value) {
    // 成功
} catch Error(string memory reason) {
    // revert("reason")
} catch (bytes memory lowLevelData) {
    // assert 失败或其他错误
}
```

## 错误处理

### 三种方式对比

| 方式 | 用法 | 特点 |
|------|------|------|
| `require` | `require(condition, "message")` | 验证输入，退还剩余 gas |
| `revert` | `revert CustomError()` | Solidity 0.8+ 推荐，省 gas |
| `assert` | `assert(condition)` | 检查内部错误，消耗所有 gas |

```solidity
// 旧方式
require(balance >= amount, "Insufficient balance");

// 新方式（推荐）
error InsufficientBalance(uint256 available, uint256 required);

function transfer(uint256 amount) public {
    if (balance < amount) {
        revert InsufficientBalance(balance, amount);
    }
    // ...
}
```

## 事件

```solidity
event Transfer(
    address indexed from,    // indexed：可过滤
    address indexed to,
    uint256 amount           // 非 indexed
);

function transfer(address to, uint256 amount) public {
    // ... 执行转账
    emit Transfer(msg.sender, to, amount);
}
```

**前端监听：**
```javascript
contract.on("Transfer", (from, to, amount, event) => {
    console.log(`${from} sent ${amount} to ${to}`);
});
```

## 修饰符

```solidity
modifier onlyOwner() {
    require(msg.sender == owner, "Not owner");
    _;  // 函数体插入位置
}

modifier nonReentrant() {
    require(!locked, "Reentrant call");
    locked = true;
    _;
    locked = false;
}

function withdraw() public onlyOwner nonReentrant {
    // 函数体
}
```

## 继承

```solidity
// 父合约
contract Ownable {
    address public owner;
    
    modifier onlyOwner() {
        require(msg.sender == owner);
        _;
    }
}

// 子合约
contract MyToken is Ownable {
    function mint() public onlyOwner {
        // 继承的修饰符可用
    }
}

// 多继承（按从最基类到最派生排序）
contract MyContract is Base1, Base2, Base3 {
    constructor() Base1() Base2() Base3() {}
}

// 虚函数和重写
contract Base {
    function foo() public pure virtual returns (string memory) {
        return "base";
    }
}

contract Derived is Base {
    function foo() public pure override returns (string memory) {
        return "derived";
    }
}
```

## 全局变量

```solidity
// 区块信息
block.number      // 当前区块号
block.timestamp   // 当前区块时间戳（uint256）
block.difficulty  // 区块难度
block.gaslimit    // 区块 gas 限制
block.coinbase    // 矿工地址

// 交易信息
msg.sender        // 调用者地址
msg.value         // 发送的 ETH（wei）
msg.data          // 完整调用数据
msg.sig           // 函数选择器（前 4 字节）
msg.gas           // 剩余 gas

tx.origin         // 交易发起者（⚠️ 避免使用）
tx.gasprice       // gas 价格

gasleft()         // 剩余 gas

// 地址相关
address(this).balance     // 合约余额
address.balance           // 地址余额
address.code              // 地址的代码
address.codehash          // 代码哈希

// 类型转换
uint256(uint160(address)) // address → uint256
address(uint160(uint256)) // uint256 → address
```

## 内置函数

```solidity
// 加密函数
keccak256(bytes memory) returns (bytes32)  // SHA-3
sha256(bytes memory) returns (bytes32)     // SHA-256
ripemd160(bytes memory) returns (bytes20)  // RIPEMD-160
ecrecover(bytes32 hash, uint8 v, bytes32 r, bytes32 s) returns (address)  // 恢复签名地址

// ABI 编码/解码
abi.encode(...) returns (bytes memory)        // 标准编码
abi.encodePacked(...) returns (bytes memory)  // 紧凑编码
abi.encodeWithSelector(bytes4 selector, ...)  // 带选择器编码
abi.encodeWithSignature(string memory signature, ...)  // 带签名编码
abi.decode(bytes memory, (...)) returns (...) // 解码

// 数学
addmod(uint256 x, uint256 y, uint256 k) returns (uint256)  // (x + y) % k
mulmod(uint256 x, uint256 y, uint256 k) returns (uint256)  // (x * y) % k
```

## 接收 ETH

```solidity
// receive：纯 ETH 转账时调用
receive() external payable {
    emit Deposit(msg.sender, msg.value);
}

// fallback：调用不存在的函数时
fallback() external payable {
    // 可记录或拒绝
}

// 两者区别：
// receive()：msg.data 为空且 msg.value > 0
// fallback()：msg.data 不为空，或 receive 不存在
```

## 合约间调用

```solidity
// 方式 1：接口调用
interface IToken {
    function transfer(address to, uint256 amount) external returns (bool);
}

function callToken(address token) external {
    IToken(token).transfer(msg.sender, 100);
}

// 方式 2：低级 call（返回 success boolean）
function lowLevelCall(address target) external {
    (bool success, bytes memory data) = target.call{value: 1 ether}(
        abi.encodeWithSignature("someFunction(uint256)", 123)
    );
    require(success, "Call failed");
}

// 方式 3：delegatecall（在调用者上下文中执行）
function delegateCall(address target) external {
    (bool success, ) = target.delegatecall(
        abi.encodeWithSignature("someFunction()")
    );
    require(success, "Delegatecall failed");
}

// 方式 4：staticcall（不修改状态）
function staticCall(address target) external view {
    (bool success, bytes memory data) = target.staticcall(
        abi.encodeWithSignature("getValue()")
    );
    require(success, "Staticcall failed");
}
```

---
*下一章：智能合约安全*
