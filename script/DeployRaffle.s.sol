// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {Raffle} from "../src/Raffle.sol";
import {CreateSubscription, FundSubscriptionCheckinChains, AddConsumer} from "./Interaction.s.sol";
import {LinkToken} from "../test/Mocks/LinkToken.sol";

contract DeployRaffle is Script {
    function run() external returns (Raffle, HelperConfig) {
        HelperConfig helperConfig = new HelperConfig();
        (
            uint256 entranceFee,
            uint256 interval,
            address vrfCoordinator,
            bytes32 gasLane,
            uint64 subscriptionId,
            uint32 callbackGasLimit,
            address Link
        ) = helperConfig.activeNetworkConfig();

        // CreateSubscription
        if (subscriptionId == 0) {
            CreateSubscription createSubscription = new CreateSubscription();
            subscriptionId = createSubscription.createSubscription(vrfCoordinator, subscriptionId);
        }

        //FundSubscription
        FundSubscriptionCheckinChains fundSubscription = new FundSubscriptionCheckinChains();
        fundSubscription.fundSubscriptionWithDiffChains(vrfCoordinator, subscriptionId, Link);

        vm.startBroadcast();
        Raffle raffle =
            new Raffle(entranceFee, interval, vrfCoordinator, gasLane, subscriptionId, callbackGasLimit, Link);
        vm.stopBroadcast();

        // AddConsumer
        AddConsumer addConsumer = new AddConsumer();
        addConsumer.addConsumer(address(raffle), vrfCoordinator, subscriptionId);

        return (raffle, helperConfig);
    }
}
