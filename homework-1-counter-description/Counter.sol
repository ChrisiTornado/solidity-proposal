// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

// Homework 1
// Task: add a query function that returns the counter's description.
// Everything else stays the same as the lesson's Counter contract.

contract Example {

    // This is the owner of the contract
    address owner;

    // Holds the counter's number and description
    struct Counter {
        uint number;
        string description;
    }

    // Instance of our Counter, initialized in the constructor
    Counter counter;

    // Only the owner may change the counter
    modifier onlyOwner() {
        require(msg.sender == owner, "Only the owner can increment or decrement the counter");
        _;
    }

    // Runs once on deployment: sets the owner and the counter's initial state
    constructor(uint initial_value, string memory description) {
        owner = msg.sender;
        counter = Counter(initial_value, description);
    }

    // Execute function: increases the counter by one (costs gas)
    function increment_counter() external onlyOwner {
        counter.number += 1;
    }

    // Execute function: decreases the counter by one (costs gas)
    function decrement_counter() external onlyOwner {
        counter.number -= 1;
    }

    // Query function: returns the current number of the counter
    function get_counter_value() external view returns(uint) {
        return counter.number;
    }

    // NEW (Homework 1)
    // Query function: returns the description of the counter.
    // It only reads data, so it is marked `view` and costs no gas when called externally.
    // Strings are dynamic, so the return value must be placed in `memory`.
    function get_counter_description() external view returns(string memory) {
        return counter.description;
    }
}
