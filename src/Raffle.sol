// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {VRFCoordinatorV2Interface} from "@chainlink/contracts/src/v0.8/vrf/interfaces/VRFCoordinatorV2Interface.sol";
import {VRFConsumerBaseV2} from "@chainlink/contracts/src/v0.8/vrf/VRFConsumerBaseV2.sol";

error Raffle__RaffleEntranceFailed();
error Raffle__RaffleIsNotOpen();
error Raffle__RaffleUpkeepNotNeeded(uint256 balance, uint256 players, uint256 raffleState);
error Raffle__RaffleTransferFailed();

/**
 * @dev using chainlink vrf Cordinator
 * @title Raffle Contract
 * @notice this raffle allow users to join by paying an entrance fee
 * the fee generated from this raffle will be sent to the winner
 * @author psalmsprint
 */
contract Raffle is VRFConsumerBaseV2 {
    /* State Variable */
    uint16 private constant REQUEST_CONFIRMATION = 2;
    uint32 private constant NUM_WORDS = 1;

    address private immutable i_owner;
    uint256 private immutable i_entranceFee;
    uint256 private immutable i_interval;
    VRFCoordinatorV2Interface private immutable i_vrfCoordinator;
    bytes32 private immutable i_gasLane;
    uint64 private immutable i_subscriptionId;
    uint32 private immutable i_callbackGasLimit;

    mapping(address => bool) private s_isPlayer;
    address payable[] private s_players;
    RaffleState private s_raffleState;
    uint256 private s_raffleBalance;
    uint256 private s_raffleStart;
    address private s_recentWinner;

    /* Events */
    event RaffleEntered(address indexed sender, uint256 amount);
    event RaffleWinner(address indexed winner);
    event RaffleRequestId(uint256 Id);

    /* Enum */
    enum RaffleState {
        OPEN,
        CALCULATING
    }

    constructor(
        uint256 entranceFee,
        uint256 interval,
        address vrfCoordinator,
        bytes32 gasLane,
        uint64 subscriptionId,
        uint32 callbackGasLimit,
        address /* Link */
    ) VRFConsumerBaseV2(vrfCoordinator) {
        i_owner = msg.sender;
        i_entranceFee = entranceFee;
        i_interval = interval;
        i_vrfCoordinator = VRFCoordinatorV2Interface(vrfCoordinator);
        i_gasLane = gasLane;
        i_subscriptionId = subscriptionId;
        i_callbackGasLimit = callbackGasLimit;
        s_raffleStart = block.timestamp;
        s_raffleState = RaffleState.OPEN;
    }

    function enterRaffle() external payable {
        if (msg.value < i_entranceFee) {
            revert Raffle__RaffleEntranceFailed();
        }

        if (!s_isPlayer[msg.sender]) {
            s_players.push(payable(msg.sender));
            s_isPlayer[msg.sender] = true;
        }

        if (s_raffleState != RaffleState.OPEN) {
            revert Raffle__RaffleIsNotOpen();
        }

        s_raffleBalance += msg.value;

        emit RaffleEntered(msg.sender, msg.value);
    }

    function checkUpkeep(bytes memory /* checkData */ )
        public
        view
        returns (bool upkeepNeeded, bytes memory /* performData */ )
    {
        bool hasBalance = s_raffleBalance > 0;
        bool hasPlayers = s_players.length > 0;
        bool timeHasPassed = block.timestamp > (s_raffleStart + i_interval);
        bool isOpen = s_raffleState == RaffleState.OPEN;

        upkeepNeeded = (hasBalance && hasPlayers && timeHasPassed && isOpen);

        return (upkeepNeeded, "");
    }

    function performUpkeep(bytes calldata /* performData */ ) public {
        (bool upkeepNeeded,) = checkUpkeep("");

        if (!upkeepNeeded) {
            revert Raffle__RaffleUpkeepNotNeeded(s_raffleBalance, s_players.length, uint256(s_raffleState));
        }

        s_raffleState = RaffleState.CALCULATING;

        uint256 s_requestId = i_vrfCoordinator.requestRandomWords(
            i_gasLane, i_subscriptionId, REQUEST_CONFIRMATION, i_callbackGasLimit, NUM_WORDS
        );

        emit RaffleRequestId(s_requestId);
    }

    function fulfillRandomWords(uint256, /* requestId */ uint256[] memory randomWords) internal override {
        uint256 playersIndex = s_players.length;
        uint256 winnerIndex = randomWords[0] % playersIndex;
        address payable winner = s_players[winnerIndex];

        s_recentWinner = winner;

        (bool success,) = winner.call{value: s_raffleBalance}("");
        if (!success) {
            revert Raffle__RaffleTransferFailed();
        }

        s_players = new address payable[](0);
        s_raffleStart = block.timestamp;
        s_raffleState = RaffleState.OPEN;
        s_raffleBalance = 0;

        emit RaffleWinner(winner);
    }

    function getEntranceFee() external view returns (uint256) {
        return i_entranceFee;
    }

    function getPlayers(uint256 index) external view returns (address) {
        return s_players[index];
    }

    function getPlayersCount() external view returns (uint256) {
        return s_players.length;
    }

    function getRaffleState() external view returns (RaffleState) {
        return s_raffleState;
    }

    function getInterval() external view returns (uint256) {
        return i_interval;
    }

    function getRaffleBalance() external view returns (uint256) {
        return s_raffleBalance;
    }

    function getRecentWinner() external view returns (address) {
        return s_recentWinner;
    }

    function getRaffleStart() external view returns (uint256) {
        return s_raffleStart;
    }

    function getVrfCoordinatorAddr() external view returns (address) {
        return address(i_vrfCoordinator);
    }

    function getSubscriptionId() external view returns (uint64) {
        return i_subscriptionId;
    }
}
