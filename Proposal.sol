// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract Proposal {
    uint256 counter;
    string description;

    constructor(string memory _description) {
        description = _description;
    }
    
    function getCounter() public view returns (uint256) {
        return counter;
    }

    function getDescription() public view returns (string memory) {
        return description;
    }
}