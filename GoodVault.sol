// SPDX-License-Identifier: MIT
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
