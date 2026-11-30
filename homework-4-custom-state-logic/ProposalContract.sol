// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

// Homework 4
// Task: replace the lesson's calculateCurrentState logic with your own.
//
// My logic: "two-thirds supermajority with an abstention check"
//   - Pass votes count as abstentions: they do not support or oppose.
//   - Decisive votes = approve + reject.
//   - A proposal succeeds only if ALL of these are true:
//       1. there is at least one approve vote,
//       2. approve votes are at least two thirds of the decisive votes
//          (approve * 3 >= decisive * 2, integer math, no rounding issues),
//       3. more voters took a side than abstained (decisive > pass),
//          so a proposal cannot succeed when most people did not care.
//
// Examples:
//   approve 2, reject 1, pass 0 -> 6 >= 6 and 3 > 0      -> true
//   approve 3, reject 2, pass 0 -> 9 >= 10 fails          -> false
//   approve 2, reject 0, pass 3 -> 2 > 3 fails            -> false
//   approve 0, reject 0, pass 1 -> no approve votes       -> false

contract ProposalContract {
    // ****************** Data ***********************

    //Owner
    address owner;

    uint256 private counter;

    struct Proposal {
        string title; // Short title of the proposal
        string description; // Description of the proposal
        uint256 approve; // Number of approve votes
        uint256 reject; // Number of reject votes
        uint256 pass; // Number of pass votes
        uint256 total_vote_to_end; // When the total votes in the proposal reaches this limit, proposal ends
        bool current_state; // This shows the current state of the proposal, meaning whether if passes of fails
        bool is_active; // This shows if others can vote to our contract
    }

    mapping(uint256 => Proposal) proposal_history; // Recordings of previous proposals

    address[] private voted_addresses;

    //constructor
    constructor() {
        owner = msg.sender;
        voted_addresses.push(msg.sender);
    }

    modifier onlyOwner() {
        require(msg.sender == owner);
        _;
    }

    modifier active() {
        require(proposal_history[counter].is_active == true, "The proposal is not active");
        _;
    }

    modifier newVoter(address _address) {
        require(!isVoted(_address), "Address has already voted");
        _;
    }

    // ****************** Execute Functions ***********************

    function setOwner(address new_owner) external onlyOwner {
        owner = new_owner;
    }

    function create(
        string calldata _title,
        string calldata _description,
        uint256 _total_vote_to_end
    ) external onlyOwner {
        counter += 1;
        proposal_history[counter] = Proposal(_title, _description, 0, 0, 0, _total_vote_to_end, false, true);
    }

    function vote(uint8 choice) external active newVoter(msg.sender) {
        Proposal storage proposal = proposal_history[counter];
        uint256 total_vote = proposal.approve + proposal.reject + proposal.pass;

        voted_addresses.push(msg.sender);

        if (choice == 1) {
            proposal.approve += 1;
            proposal.current_state = calculateCurrentState();
        } else if (choice == 2) {
            proposal.reject += 1;
            proposal.current_state = calculateCurrentState();
        } else if (choice == 0) {
            proposal.pass += 1;
            proposal.current_state = calculateCurrentState();
        }

        if ((proposal.total_vote_to_end - total_vote == 1) && (choice == 1 || choice == 2 || choice == 0)) {
            proposal.is_active = false;
            voted_addresses = [owner];
        }
    }

    // NEW (Homework 4): my own state calculation, see the explanation at the top.
    function calculateCurrentState() private view returns(bool) {
        Proposal storage proposal = proposal_history[counter];

        uint256 approve = proposal.approve;
        uint256 reject = proposal.reject;
        uint256 pass = proposal.pass;

        uint256 decisive = approve + reject;

        // 1. Nobody approved -> it cannot succeed
        if (approve == 0) {
            return false;
        }

        // 2. Too many abstentions -> not enough participation
        if (decisive <= pass) {
            return false;
        }

        // 3. Two-thirds supermajority of the decisive votes
        return approve * 3 >= decisive * 2;
    }

    // ****************** Query Functions ***********************

    function isVoted(address _address) public view returns (bool) {
        for (uint i = 0; i < voted_addresses.length; i++) {
            if (voted_addresses[i] == _address) {
                return true;
            }
        }
        return false;
    }
}
