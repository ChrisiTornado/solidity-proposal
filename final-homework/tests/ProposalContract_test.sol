// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

// Remix unit tests for ProposalContract.
// In Remix: open the "Solidity Unit Testing" plugin, select this file and click "Run".

import "remix_tests.sol";
import "../contracts/ProposalContract.sol";

// Each Voter has its own address, so the tests can act as several different voters.
// It only has a fallback (no normal functions), because Remix treats every contract
// in this file as a test contract and test methods can't take parameters.
contract Voter {
    fallback(bytes calldata input) external returns (bytes memory) {
        (address target, uint8 choice) = abi.decode(input, (address, uint8));
        ProposalContract(target).vote(choice);
        return "";
    }
}

// Helpers outside of any contract, so Remix doesn't see them as test methods.

// Lets `voter` vote and returns whether it worked and the revert reason if it didn't.
function tryVote(Voter voter, ProposalContract pc, uint8 choice) returns (bool ok, string memory reason) {
    bytes memory data;
    (ok, data) = address(voter).call(abi.encode(address(pc), choice));
    if (!ok && data.length >= 68) {
        // skip the 4 byte Error(string) selector, then decode the message
        assembly {
            let len := mload(data)
            data := add(data, 4)
            mstore(data, sub(len, 4))
        }
        reason = abi.decode(data, (string));
    }
}

// Lets `voter` vote and fails the test if the vote reverts.
function castVote(Voter voter, ProposalContract pc, uint8 choice) {
    (bool ok, string memory reason) = tryVote(voter, pc, choice);
    require(ok, reason);
}

// Tests are split into two contracts so each stays under the 24 KB contract size limit.
contract ProposalCreateTest {
    ProposalContract pc;
    Voter v1;
    Voter v2;
    Voter v3;

    function beforeEach() public {
        pc = new ProposalContract();
        v1 = new Voter();
        v2 = new Voter();
        v3 = new Voter();
    }

    function testCreateStoresTitleAndDescription() public {
        pc.create("Title A", "Description A", 3);
        ProposalContract.Proposal memory p = pc.getCurrentProposal();

        Assert.equal(p.title, "Title A", "title should be stored");
        Assert.equal(p.description, "Description A", "description should be stored");
        Assert.equal(p.total_vote_to_end, uint256(3), "vote limit should be stored");
        Assert.ok(p.is_active, "new proposal should be active");
        Assert.equal(pc.getCurrentProposalId(), uint256(1), "first proposal id should be 1");
    }

    function testOnlyOwnerCanCreate() public {
        // Hand ownership to v1, then check that this test contract (no longer the owner)
        // is refused.
        pc.setOwner(address(v1));
        try pc.create("T", "D", 1) {
            Assert.ok(false, "non-owner should not be able to create");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Only the owner can call this function", "wrong revert reason");
        }
    }

    function testZeroVoteLimitRejected() public {
        try pc.create("T", "D", 0) {
            Assert.ok(false, "vote limit 0 should revert");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Vote limit must be greater than zero", "wrong revert reason");
        }
    }

    function testCannotVoteWithoutProposal() public {
        (bool ok, string memory reason) = tryVote(v1, pc, 1);
        Assert.ok(!ok, "voting with no proposal should revert");
        Assert.equal(reason, "The proposal is not active", "wrong revert reason");
    }

    function testInvalidChoiceRejected() public {
        pc.create("T", "D", 10);
        (bool ok, string memory reason) = tryVote(v1, pc, 3);
        Assert.ok(!ok, "choice 3 should revert");
        Assert.equal(reason, "Invalid choice: use 0 (pass), 1 (approve) or 2 (reject)", "wrong revert reason");
        Assert.ok(!pc.isVoted(address(v1)), "invalid vote must not use up the voter's vote");
    }

    function testTerminateAndCreateNext() public {
        pc.create("First", "D", 10);
        castVote(v1, pc, 1);
        pc.terminateProposal();
        Assert.ok(!pc.getProposal(1).is_active, "first proposal should be terminated");

        pc.create("Second", "D", 10);
        Assert.equal(pc.getCurrentProposal().title, "Second", "second proposal should be current");
        Assert.ok(!pc.isVoted(address(v1)), "voters reset for the new proposal");
        castVote(v1, pc, 2);
        Assert.equal(pc.getCurrentProposal().reject, uint256(1), "v1 can vote on the new proposal");
        Assert.equal(pc.getProposal(1).approve, uint256(1), "history keeps the old proposal");
    }

    function testCannotCreateWhileActive() public {
        pc.create("First", "D", 10);
        try pc.create("Second", "D", 10) {
            Assert.ok(false, "creating while a proposal is active should revert");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Terminate the current proposal first", "wrong revert reason");
        }
    }
}

contract ProposalVoteTest {
    ProposalContract pc;
    Voter v1;
    Voter v2;
    Voter v3;

    function beforeEach() public {
        pc = new ProposalContract();
        v1 = new Voter();
        v2 = new Voter();
        v3 = new Voter();
    }

    function testVotesAreCounted() public {
        pc.create("T", "D", 10);
        castVote(v1, pc, 1);
        castVote(v2, pc, 2);
        castVote(v3, pc, 0);

        ProposalContract.Proposal memory p = pc.getCurrentProposal();
        Assert.equal(p.approve, uint256(1), "approve count");
        Assert.equal(p.reject, uint256(1), "reject count");
        Assert.equal(p.pass, uint256(1), "pass count");
        Assert.ok(pc.isVoted(address(v1)), "v1 should be marked as voted");
    }

    function testCannotVoteTwice() public {
        pc.create("T", "D", 10);
        castVote(v1, pc, 1);
        (bool ok, string memory reason) = tryVote(v1, pc, 1);
        Assert.ok(!ok, "double vote should revert");
        Assert.equal(reason, "Address has already voted", "wrong revert reason");
    }

    function testOwnerCannotVote() public {
        pc.create("T", "D", 10);
        try pc.vote(1) {
            Assert.ok(false, "owner vote should revert");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Address has already voted", "wrong revert reason");
        }
    }

    function testProposalEndsAtVoteLimit() public {
        pc.create("T", "D", 2);
        castVote(v1, pc, 1);
        Assert.ok(pc.getCurrentProposal().is_active, "still active after 1 of 2 votes");
        castVote(v2, pc, 1);
        Assert.ok(!pc.getCurrentProposal().is_active, "inactive after 2 of 2 votes");

        (bool ok, string memory reason) = tryVote(v3, pc, 1);
        Assert.ok(!ok, "voting on an ended proposal should revert");
        Assert.equal(reason, "The proposal is not active", "wrong revert reason");
    }

    // Custom logic: 2 approve, 1 reject -> exactly two thirds -> succeeds
    function testStateTwoThirdsSucceeds() public {
        pc.create("T", "D", 3);
        castVote(v1, pc, 1);
        castVote(v2, pc, 1);
        castVote(v3, pc, 2);
        Assert.ok(pc.getCurrentProposal().current_state, "2/3 approve should succeed");
    }

    // Custom logic: 1 approve, 1 reject -> below two thirds -> fails
    function testStateBelowTwoThirdsFails() public {
        pc.create("T", "D", 2);
        castVote(v1, pc, 1);
        castVote(v2, pc, 2);
        Assert.ok(!pc.getCurrentProposal().current_state, "1/2 approve should fail");
    }

    // Custom logic: 1 approve, 2 pass -> too many abstentions -> fails
    function testStateTooManyAbstentionsFails() public {
        pc.create("T", "D", 3);
        castVote(v1, pc, 1);
        castVote(v2, pc, 0);
        castVote(v3, pc, 0);
        Assert.ok(!pc.getCurrentProposal().current_state, "abstentions outweigh decisive votes");
    }
}
