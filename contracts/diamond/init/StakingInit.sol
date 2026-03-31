// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {LibStakingStorage} from "../libraries/LibStakingStorage.sol";

contract StakingInit {
    function init(
        address stakingToken,
        address rewardToken,
        uint256 rewardRate,
        uint256 lockPeriod,
        uint256 penaltyRate
    ) external {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();

        require(!s.initialized, "StakingInit: already initialized");
        require(stakingToken != address(0), "Invalid staking token");
        require(rewardToken != address(0), "Invalid reward token");
        require(penaltyRate <= 10000, "Penalty rate too high");

        s.stakingToken = stakingToken;
        s.rewardToken = rewardToken;
        s.rewardRate = rewardRate;
        s.lockPeriod = lockPeriod;
        s.penaltyRate = penaltyRate;
        s.lastUpdateTime = block.timestamp;
        s.initialized = true;
    }
}
