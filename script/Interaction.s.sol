// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {VRFCoordinatorV2Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2Mock.sol";
import {VRFCoordinatorV2Interface} from "@chainlink/contracts/src/v0.8/vrf/interfaces/VRFCoordinatorV2Interface.sol";
import {IERC20} from "forge-std/interfaces/IERC20.sol";
import {DevOpsTools} from "@devopstools/src/DevOpsTools.sol";
import {Raffle} from "../src/Raffle.sol";
import {LinkTokenInterface} from "../test/Mocks/LinkTokenInterface.sol";

contract CreateSubscription is Script {
    function createSubscription(address vrfCoordinator, uint64 subscriptionId) public returns (uint64) {
        uint64 subId;

        if (block.chainid == 11155111 || block.chainid == 1) {
            subId = subscriptionId;
        } else {
            console.log(block.chainid, "on-chainId");
            vm.startBroadcast();
            subId = VRFCoordinatorV2Mock(vrfCoordinator).createSubscription();
            vm.stopBroadcast();
            console.log(vrfCoordinator, "using chainlink vrfCoordinator");
            console.log(subId, "Your subId");
        }

        return subId;
    }

    function createSubscriptionUsingConfig() public returns (uint64) {
        HelperConfig helperConfig = new HelperConfig();
        (,, address vrfCoordinator,, uint64 subscriptionId,,) = helperConfig.activeNetworkConfig();

        return createSubscription(vrfCoordinator, subscriptionId);
    }

    function run() external returns (uint64) {
        return createSubscriptionUsingConfig();
    }
}

contract FundSubscription is Script {
    uint96 FUNDING_Link_AMOUNT = 100 ether;

    function fundSubscription(address vrfCoordinator, uint64 subId) public {
        console.log(block.chainid, "on-chainId");
        vm.startBroadcast();
        VRFCoordinatorV2Mock(vrfCoordinator).fundSubscription(subId, FUNDING_Link_AMOUNT);
        vm.stopBroadcast();
        console.log(vrfCoordinator, "using chainlink vrfCoordinatorMock");
        console.log(subId, "please update your subId");
        console.log(FUNDING_Link_AMOUNT, "Amount funded in link");
    }

    function fundSubscriptionUsingConfig() public {
        HelperConfig helperConfig = new HelperConfig();
        (,, address vrfCoordinator,, uint64 subscriptionId,,) = helperConfig.activeNetworkConfig();

        fundSubscription(vrfCoordinator, subscriptionId);
    }

    function run() external {
        fundSubscriptionUsingConfig();
    }
}

contract FundSubscriptionCheckinChains is Script {
    function fundSubscriptionWithDiffChains(address vrfCoordinator, uint64 subId, address link) public {
        uint96 FUNDING_Link_AMOUNT = 100000 ether; // funding with link

        if (block.chainid == 11155111 || block.chainid == 1) {
            console.log(block.chainid, "on-chainId");
            vm.startBroadcast();
            LinkTokenInterface(link).transferAndCall(vrfCoordinator, FUNDING_Link_AMOUNT, abi.encode(subId));
            vm.stopBroadcast();
            console.log("funded with link on live network");
        } else {
            console.log(block.chainid, "on-chainId");
            vm.startBroadcast();
            VRFCoordinatorV2Mock(vrfCoordinator).fundSubscription(subId, FUNDING_Link_AMOUNT);
            vm.stopBroadcast();
            console.log(vrfCoordinator, "using chainlinkMock vrfCoordinator");
            console.log(subId, "your subId");
            console.log(FUNDING_Link_AMOUNT, "amount funded");
        }
    }

    function fundSubscriptionUsingConfigCheckingChains() public {
        HelperConfig helperConfig = new HelperConfig();
        (,, address vrfCoordinator,, uint64 subscriptionId,, address Link) = helperConfig.activeNetworkConfig();

        fundSubscriptionWithDiffChains(vrfCoordinator, subscriptionId, Link);
    }

    function run() external {
        fundSubscriptionUsingConfigCheckingChains();
    }
}

contract AddConsumer is Script {
    function addConsumer(address raffle, address vrfCoordinator, uint64 subId) public {
        if (block.chainid == 11155111 || block.chainid == 1) {
            console.log(block.chainid, "on-chainId");
            vm.startBroadcast();
            VRFCoordinatorV2Interface(vrfCoordinator).addConsumer(subId, raffle);
            vm.stopBroadcast();
            console.log("added consumer on live network");
        } else {
            console.log(block.chainid, "chainid");
            vm.startBroadcast();
            VRFCoordinatorV2Mock(vrfCoordinator).addConsumer(subId, raffle);
            vm.stopBroadcast();
            console.log(vrfCoordinator, "using chainlink vrfCoordinatormock");
            console.log(subId, "your subId");
            console.log(raffle, "consumer added");
        }
    }

    function addConsumerUsingConfig(address raffle) public {
        HelperConfig helperConfig = new HelperConfig();
        (,, address vrfCoordinator,, uint64 subscriptionId,,) = helperConfig.activeNetworkConfig();

        addConsumer(raffle, vrfCoordinator, subscriptionId);
    }

    function run() external {
        address mostRecentlyDeployed = DevOpsTools.get_most_recent_deployment("Raffle", block.chainid);

        addConsumerUsingConfig(mostRecentlyDeployed);
    }
}
