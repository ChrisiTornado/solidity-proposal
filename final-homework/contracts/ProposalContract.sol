// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

/// @title ProposalContract (final homework)
/// @notice A simple voting system: the owner creates proposals, other addresses vote
///         approve (1), reject (2) or pass (0). A proposal ends automatically when
///         its vote limit is reached, or when the owner terminates it.
/// @dev Compared with the lesson's final contract this version adds:
///      - a `title` field (Homework 2) taken by `create` (Homework 3)
///      - a custom state calculation (Homework 4)
///      - a few fixes found while testing, marked with "FIX" below.
contract ProposalContract {
    // ****************** Data ***********************

    // Owner
    address owner;

    // Id of the latest proposal (0 means no proposal has been created yet)
    uint256 private counter;

    struct Proposal {
        string title; // Short title of the proposal
        string description; // Description of the proposal
        uint256 approve; // Number of approve votes
        uint256 reject; // Number of reject votes
        uint256 pass; // Number of pass votes
        uint256 total_vote_to_end; // When the total votes in the proposal reaches this limit, proposal ends
        bool current_state; // This shows the current state of the proposal, meaning whether it passes or fails
        bool is_active; // This shows if others can vote to our contract
    }

    mapping(uint256 => Proposal) proposal_history; // Recordings of previous proposals

    address[] private voted_addresses;

    // ****************** Events ***********************

    event ProposalCreated(uint256 indexed id, string title, uint256 total_vote_to_end);
    event Voted(uint256 indexed id, address indexed voter, uint8 choice);
    event ProposalEnded(uint256 indexed id, bool current_state);

    // constructor
    constructor() {
        owner = msg.sender;
        voted_addresses.push(msg.sender);
    }

    // ****************** Modifiers ***********************

    modifier onlyOwner() {
        require(msg.sender == owner, "Only the owner can call this function");
        _;
    }

    modifier active() {
        require(proposal_history[counter].is_active == true, "The proposal is not active");
        _;
    }

    // FIX: the lesson's final version said "Address has not voted yet", which is the opposite
    // of what this check means.
    modifier newVoter(address _address) {
        require(!isVoted(_address), "Address has already voted");
        _;
    }

    // ****************** Execute Functions ***********************

    function setOwner(address new_owner) external onlyOwner {
        require(new_owner != address(0), "New owner cannot be the zero address");
        owner = new_owner;
        // FIX: the new owner must not be able to vote on the current proposal either.
        voted_addresses.push(new_owner);
    }

    function create(
        string calldata _title,
        string calldata _description,
        uint256 _total_vote_to_end
    ) external onlyOwner {
        // FIX: a limit of 0 would make `total_vote_to_end - total_vote` underflow on the
        // first vote, so nobody could ever vote.
        require(_total_vote_to_end > 0, "Vote limit must be greater than zero");
        // FIX: do not silently replace a proposal people are still voting on.
        require(!proposal_history[counter].is_active, "Terminate the current proposal first");

        counter += 1;
        proposal_history[counter] = Proposal(_title, _description, 0, 0, 0, _total_vote_to_end, false, true);
        // FIX: start each proposal with a clean voter list (a terminated proposal did not reset it).
        voted_addresses = [owner];

        emit ProposalCreated(counter, _title, _total_vote_to_end);
    }

    function vote(uint8 choice) external active newVoter(msg.sender) {
        // FIX: reject unknown choices instead of recording the voter without counting a vote.
        require(choice <= 2, "Invalid choice: use 0 (pass), 1 (approve) or 2 (reject)");

        Proposal storage proposal = proposal_history[counter];
        uint256 total_vote = proposal.approve + proposal.reject + proposal.pass;

        voted_addresses.push(msg.sender);

        if (choice == 1) {
            proposal.approve += 1;
        } else if (choice == 2) {
            proposal.reject += 1;
        } else {
            proposal.pass += 1;
        }
        proposal.current_state = calculateCurrentState();

        emit Voted(counter, msg.sender, choice);

        // This was the last vote needed: end the proposal
        if (proposal.total_vote_to_end - total_vote == 1) {
            proposal.is_active = false;
            voted_addresses = [owner];
            emit ProposalEnded(counter, proposal.current_state);
        }
    }

    function terminateProposal() external onlyOwner active {
        proposal_history[counter].is_active = false;
        voted_addresses = [owner];
        emit ProposalEnded(counter, proposal_history[counter].current_state);
    }

    // Custom logic (Homework 4): "two-thirds supermajority with an abstention check"
    //   - Pass votes are abstentions.
    //   - decisive = approve + reject
    //   - Succeeds only if: approve > 0, decisive > pass, and approve >= 2/3 of decisive.
    function calculateCurrentState() private view returns(bool) {
        Proposal storage proposal = proposal_history[counter];

        uint256 approve = proposal.approve;
        uint256 reject = proposal.reject;
        uint256 pass = proposal.pass;

        uint256 decisive = approve + reject;

        if (approve == 0) {
            return false;
        }

        if (decisive <= pass) {
            return false;
        }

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

    function getCurrentProposal() external view returns(Proposal memory) {
        return proposal_history[counter];
    }

    function getProposal(uint256 number) external view returns(Proposal memory) {
        return proposal_history[number];
    }

    function getCurrentProposalId() external view returns(uint256) {
        return counter;
    }

    function getOwner() external view returns(address) {
        return owner;
    }
}
