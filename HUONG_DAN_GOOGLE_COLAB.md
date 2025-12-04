# HƯỚNG DẪN THỰC HIỆN BÀI LAB TRÊN GOOGLE COLAB

## Bước 1: Mở Google Colab
1. Truy cập: https://colab.research.google.com/
2. Tạo notebook mới: File → New notebook

## Bước 2: Cài đặt môi trường

Chạy từng cell sau:

```python
# Cell 1: Cài đặt Slither và các dependencies
!pip install slither-analyzer
!pip install solc-select
```

```python
# Cell 2: Cài đặt và kích hoạt Solidity compiler
!solc-select install 0.8.0
!solc-select use 0.8.0
```

```python
# Cell 3: Kiểm tra cài đặt
!solc --version
!slither --version
```

## Bước 3: Tạo file BadVault.sol

```python
# Cell 4: Tạo file BadVault.sol
code = '''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract BadVault {
    mapping(address => uint) public balances;
    address public owner;

    constructor() {
        owner = msg.sender;
    }

    function deposit() public payable {
        balances[tx.origin] += msg.value; // Lỗi: Sử dụng tx.origin
    }

    function withdraw() public {
        uint amount = balances[msg.sender];
        (bool success, ) = msg.sender.call{value: amount}(""); // Lỗi: Unchecked return value & Reentrancy
        balances[msg.sender] = 0; // Lỗi: CEI pattern vi phạm
    }
    
    function suicide() public {
        selfdestruct(payable(owner)); // Lỗi: Dangerous & Deprecated
    }
    
    function getBalance() public view returns (uint) {
        return address(this).balance;
    }
}
'''

with open('BadVault.sol', 'w') as f:
    f.write(code)

print("✅ File BadVault.sol đã được tạo!")
```

## Bước 4: Chạy Slither để quét lỗi (YÊU CẦU 1)

```python
# Cell 5: Quét lỗi với Slither
!slither BadVault.sol
```

**📸 Chụp màn hình kết quả này cho báo cáo!**

Bạn sẽ thấy các lỗi như:
- 🔴 **HIGH**: Reentrancy vulnerabilities
- 🟡 **MEDIUM**: tx-origin for authorization
- 🟠 **LOW**: Deprecated selfdestruct
- 🔵 **INFO**: Các lỗi khác

## Bước 5: Tạo GoodVault.sol - Fix các lỗi (YÊU CẦU 2)

```python
# Cell 6: Tạo GoodVault.sol đã được sửa
good_code = '''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract GoodVault is ReentrancyGuard {
    mapping(address => uint) public balances;
    address public owner;

    constructor() {
        owner = msg.sender;
    }

    function deposit() public payable {
        balances[msg.sender] += msg.value; // FIX: Dùng msg.sender thay vì tx.origin
    }

    // FIX: Áp dụng ReentrancyGuard và CEI pattern
    function withdraw() public nonReentrant {
        uint amount = balances[msg.sender];
        require(amount > 0, "Insufficient balance");
        
        // CEI Pattern: Checks-Effects-Interactions
        balances[msg.sender] = 0; // Effect trước
        
        (bool success, ) = msg.sender.call{value: amount}(""); // Interaction sau
        require(success, "Transfer failed");
    }
    
    // FIX: Xóa hàm suicide nguy hiểm, thay bằng withdraw cho owner
    function emergencyWithdraw() public {
        require(msg.sender == owner, "Only owner");
        payable(owner).transfer(address(this).balance);
    }
    
    function getBalance() public view returns (uint) {
        return address(this).balance;
    }
}
'''

with open('GoodVault.sol', 'w') as f:
    f.write(good_code)

print("✅ File GoodVault.sol đã được tạo!")
```

**LƯU Ý**: Nếu không có OpenZeppelin, dùng version đơn giản:

```python
# Cell 6B: GoodVault.sol không dùng OpenZeppelin
good_code_simple = '''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract GoodVault {
    mapping(address => uint) public balances;
    address public owner;
    bool private locked; // Reentrancy guard thủ công

    constructor() {
        owner = msg.sender;
    }

    modifier noReentrant() {
        require(!locked, "No reentrancy");
        locked = true;
        _;
        locked = false;
    }

    function deposit() public payable {
        balances[msg.sender] += msg.value; // FIX: Dùng msg.sender
    }

    function withdraw() public noReentrant {
        uint amount = balances[msg.sender];
        require(amount > 0, "Insufficient balance");
        
        balances[msg.sender] = 0; // CEI: Effect trước
        
        (bool success, ) = msg.sender.call{value: amount}("");
        require(success, "Transfer failed");
    }
    
    function emergencyWithdraw() public {
        require(msg.sender == owner, "Only owner");
        payable(owner).transfer(address(this).balance);
    }
    
    function getBalance() public view returns (uint) {
        return address(this).balance;
    }
}
'''

with open('GoodVault.sol', 'w') as f:
    f.write(good_code_simple)

print("✅ File GoodVault.sol (simple version) đã được tạo!")
```

```python
# Cell 7: Quét lại GoodVault.sol
!slither GoodVault.sol
```

**📸 Chụp màn hình kết quả cho báo cáo!**

## Bước 6: Tạo slither.config.json (YÊU CẦU 3)

```python
# Cell 8: Tạo file cấu hình Slither
import json

config = {
    "filter_paths": "",
    "exclude_informational": True,
    "exclude_low": True,
    "exclude_optimization": True,
    "detectors_to_exclude": "solc-version,naming-convention",
    "exclude_dependencies": True
}

with open('slither.config.json', 'w') as f:
    json.dump(config, f, indent=2)

print("✅ File slither.config.json đã được tạo!")

# Hiển thị nội dung
with open('slither.config.json', 'r') as f:
    print(f.read())
```

```python
# Cell 9: Chạy Slither với config
!slither BadVault.sol --config-file slither.config.json
```

**📸 Chụp màn hình - số lỗi sẽ ít hơn!**

## YÊU CẦU 4: Printers (Trực quan hóa)

```python
# Cell 10: Human Summary
!slither BadVault.sol --print human-summary
```

```python
# Cell 11: Tạo Inheritance Graph
!slither BadVault.sol --print inheritance-graph
```

```python
# Cell 12: Liệt kê các file .dot được tạo
!ls -la *.dot
```

```python
# Cell 13: Xem nội dung file .dot
!cat BadVault.sol.inheritance-graph.dot
```

Sau đó:
1. Copy nội dung file `.dot`
2. Mở https://dreampuf.github.io/GraphvizOnline/
3. Paste vào và xem hình ảnh
4. **📸 Chụp màn hình biểu đồ**

## YÊU CẦU 5: GitHub Actions

Tạo workflow file:

```python
# Cell 14: Tạo workflow file
import os

os.makedirs('.github/workflows', exist_ok=True)

workflow = '''name: Slither Security Scan

on:
  push:
    branches: [ main, master ]
  pull_request:
    branches: [ main, master ]

jobs:
  analyze:
    runs-on: ubuntu-latest
    
    steps:
    - name: Checkout code
      uses: actions/checkout@v3
      
    - name: Set up Python
      uses: actions/setup-python@v4
      with:
        python-version: '3.11'
        
    - name: Install Slither
      run: |
        pip install slither-analyzer
        pip install solc-select
        
    - name: Install Solidity Compiler
      run: |
        solc-select install 0.8.0
        solc-select use 0.8.0
        
    - name: Run Slither
      run: |
        slither . --fail-on high --exclude-informational --exclude-low
        
    - name: Upload Slither Results
      if: always()
      uses: actions/upload-artifact@v3
      with:
        name: slither-report
        path: slither-report.json
'''

with open('.github/workflows/slither.yml', 'w') as f:
    f.write(workflow)

print("✅ File .github/workflows/slither.yml đã được tạo!")
print("\n" + workflow)
```

## Tải xuống tất cả files

```python
# Cell 15: Tạo ZIP chứa tất cả files
!zip -r Lab6_Security_Automation.zip *.sol *.json .github/ *.dot

print("✅ Đã tạo file ZIP!")
print("Tải xuống file: Lab6_Security_Automation.zip")
```

---

## 📝 CHECKLIST HOÀN THÀNH

- [ ] ✅ Chụp màn hình Slither quét BadVault.sol (nhiều lỗi)
- [ ] ✅ Source code GoodVault.sol
- [ ] ✅ Chụp màn hình Slither quét GoodVault.sol (ít lỗi hơn)
- [ ] ✅ Nội dung file slither.config.json
- [ ] ✅ Chụp màn hình Slither với config (ít lỗi hơn)
- [ ] ✅ Chụp màn hình human-summary
- [ ] ✅ Hình ảnh inheritance graph từ GraphvizOnline
- [ ] ✅ Nội dung file slither.yml
- [ ] ✅ Upload lên GitHub và chụp màn hình Actions tab

---

## 🎯 TRẢ LỜI CÂU HỎI TƯ DUY

**Tại sao Phân tích tĩnh (Static Analysis) như Slither lại nhanh hơn nhưng thường nhiều lỗi sai (false positive) hơn so với Fuzzing hay Formal Verification?**

**Trả lời:**

1. **Static Analysis (Slither)**:
   - **Ưu điểm**: Nhanh, không cần chạy code, phân tích tất cả đường đi có thể
   - **Nhược điểm**: 
     - Không có context runtime → báo cả trường hợp không bao giờ xảy ra
     - Over-approximation: Giả định tất cả path đều có thể xảy ra
     - Không hiểu business logic

2. **Fuzzing**:
   - Chạy code thật với input ngẫu nhiên
   - Chậm hơn nhưng chính xác hơn với lỗi thực tế
   - Cần runtime environment

3. **Formal Verification**:
   - Chứng minh toán học
   - Rất chính xác nhưng cực kỳ chậm và tốn kém
   - Đảm bảo 100% đúng trong phạm vi đặc tả

**Kết luận**: Slither nhanh vì chỉ đọc code, không chạy → không biết điều kiện nào thực sự xảy ra → báo cả trường hợp giả.
