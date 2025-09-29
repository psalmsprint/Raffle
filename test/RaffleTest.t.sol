// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import "../src/Raffle.sol";
import {DeployRaffle} from "../script/DeployRaffle.s.sol";
import {HelperConfig} from "../script/HelperConfig.s.sol";
import {VRFCoordinatorV2Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2Mock.sol";

contract RaffleTest is Test {
    DeployRaffle deployer;
    HelperConfig helperConfig;
    Raffle raffle;

    uint256 entranceFee = 0.1 ether;
    uint256 interval;
    address vrfCoordinator;
    bytes32 gasLane;
    uint64 subscriptionId;
    uint32 callbackGasLimit;
    address Link;

    address player = makeAddr("player");
    uint256 private constant STARTING_USER_BALANCE = 20 ether;

    event RaffleEntered(address indexed sender, uint256 amount);
    event RaffleRequestId(uint256 Id);
    event RaffleWinner(address indexed winner);

    function setUp() external {
        deployer = new DeployRaffle();
        helperConfig = new HelperConfig();

        (raffle, helperConfig) = deployer.run();

        (entranceFee, interval, vrfCoordinator, gasLane, subscriptionId, callbackGasLimit, Link) =
            helperConfig.activeNetworkConfig();

        vm.deal(player, STARTING_USER_BALANCE);
    }

    function testEntranceFee() public view {
        uint256 entranceFees = raffle.getEntranceFee();
        assert(entranceFees == entranceFee);
    }

    function testGetInterval() public view {
        assertEq(raffle.getInterval(), interval);
    }

    function testGetPlayers() public playerEnterRaffle {
        assertEq(raffle.getPlayers(0), player);
    }

    function testGetPlyaerCount() public playerEnterRaffle {
        assertEq(raffle.getPlayersCount(), 1);
    }

    function testGetRaffleState() public view {
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testGetRaffleBalance() public playerEnterRaffle {
        assertEq(raffle.getRaffleBalance(), entranceFee);
    }

    function testGetVrfCoordinator() public view {
        assertEq(raffle.getVrfCoordinatorAddr(), vrfCoordinator);
    }

    ////////////////
    // EnterRaffle//
    ///////////////

    function testRvertWhenSendLessThanEntranceFee() public {
        vm.prank(player);
        vm.expectRevert(Raffle__RaffleEntranceFailed.selector);
        raffle.enterRaffle{value: 0}();
    }

    function testRafflePassedWhenSendEntranceFee() public {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        assert(raffle.getPlayers(0) == player);
    }

    modifier playerEnterRaffle() {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();
        _;
    }

    function testRaffleDidNotAddDuplicatePlayer() public playerEnterRaffle {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        address playing = raffle.getPlayers(0);

        assertEq(playing, player);
    }

    function testRaffleUpdateDifferentUsers() public playerEnterRaffle {
        address merino;
        vm.deal(merino, STARTING_USER_BALANCE);

        vm.prank(merino);
        raffle.enterRaffle{value: entranceFee}();

        assert(raffle.getPlayers(1) == merino);
    }

    function testRaffleRevertWhenRaffleIsNotOpen() public playerEnterRaffle {
        address mike;
        vm.deal(mike, STARTING_USER_BALANCE);

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        raffle.performUpkeep("");

        raffle.getRaffleState() == Raffle.RaffleState.CALCULATING;

        vm.prank(mike);
        vm.expectRevert(Raffle__RaffleIsNotOpen.selector);
        raffle.enterRaffle{value: entranceFee}();
    }

    function testRafflePassedWhenIsOpen() public playerEnterRaffle {
        address Mike = makeAddr("Mike");
        vm.deal(Mike, STARTING_USER_BALANCE);

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        vm.prank(Mike);
        raffle.enterRaffle{value: entranceFee}();

        assert(raffle.getPlayers(1) == Mike);
    }

    function testRaffleUpdateBalanceWhenUserEnter() public playerEnterRaffle {
        assert(raffle.getRaffleBalance() == entranceFee);
    }

    function testRaffleEmitWhenPlayerEnter() public playerEnterRaffle {
        address Mike = makeAddr("Mike");
        vm.deal(Mike, STARTING_USER_BALANCE);

        vm.prank(Mike);
        vm.expectEmit(true, false, false, true);
        emit RaffleEntered(Mike, entranceFee);

        raffle.enterRaffle{value: entranceFee}();
    }

    ////////////////////
    /// CheckUpkeep////
    //////////////////

    function testCheckUpkeepPasswhenAllConditionsAreMeet() public {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(upkeepNeeded == true);
    }

    function testCheckUpFailsWhenRaffleHasNoPlayerAndBalance() public {
        vm.warp(block.timestamp + (interval + 1));

        (bool upkeepNeeded,) = raffle.checkUpkeep("");
        assert(upkeepNeeded != true);
    }

    function testCheckUpFailsWhenRaffleTimeHasNotPaased() public {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(upkeepNeeded != true);
    }

    function testCheckUpFailsWhenRaffleIsNotOpen() public {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        raffle.performUpkeep("");

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(upkeepNeeded != true);
    }

    function testRaffleFailsWhenHasNoPlayer() public {
        vm.deal(address(raffle), STARTING_USER_BALANCE);

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(upkeepNeeded == false);
    }

    function testCheckUpkeepFailAtTheExactTime() public {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + interval);

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(upkeepNeeded != true);
    }

    ////////////////////////
    //// performUpkeep ////
    //////////////////////

    function testPerfomrUpkeepRevertWhenUpKeepIsNotNeeded() public {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        vm.roll(block.number + 1);
        vm.expectRevert(
            abi.encodeWithSelector(
                Raffle__RaffleUpkeepNotNeeded.selector,
                address(raffle).balance,
                raffle.getPlayersCount(),
                uint256(raffle.getRaffleState())
            )
        );

        raffle.performUpkeep("");
    }

    function testPerformUpkeepSetRaffleStateToCalculating() public {
        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        raffle.performUpkeep("");

        assert(raffle.getRaffleState() == Raffle.RaffleState.CALCULATING);
    }

    function testPerfomrUpkeepEmitAnEvent() public {
        uint256 requestId;

        vm.prank(player);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        vm.expectEmit(true, false, false, false);
        emit RaffleRequestId(requestId);

        raffle.performUpkeep("");
    }

    ////////////////////////////
    ////  FufilRandomWords  ////
    ///////////////////////////

    function testFufilRandomWordsSelectWinnerAnTransfer() public {
        uint256 playerCounts = 100;
        // uint256 requestId;

        VRFCoordinatorV2Mock(raffle.getVrfCoordinatorAddr()).fundSubscription(raffle.getSubscriptionId(), 10000 ether);

        for (uint256 i = 0; i < playerCounts; i++) {
            address players = makeAddr(string(abi.encodePacked("players", i)));
            hoax(players, STARTING_USER_BALANCE);
            raffle.enterRaffle{value: entranceFee}();
        }
        uint256 price = raffle.getRaffleBalance();

        vm.warp(block.timestamp + (interval + 1));
        vm.roll(block.number + 1);

        vm.expectEmit(true, false, false, false);
        emit RaffleRequestId(1);
        raffle.performUpkeep("");

        VRFCoordinatorV2Mock(raffle.getVrfCoordinatorAddr()).fulfillRandomWords(1, address(raffle));

        address winner = raffle.getRecentWinner();

        assertEq(raffle.getPlayersCount(), 0);

        assertEq(address(raffle).balance, 0);
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
        assertEq(raffle.getRaffleStart() + interval, block.timestamp + interval);

        assertTrue(winner != address(0));
        assertEq(winner.balance, STARTING_USER_BALANCE + price - entranceFee);
    }
}
