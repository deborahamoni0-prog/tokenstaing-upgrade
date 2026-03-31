// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {LibDiamond} from "../libraries/LibDiamond.sol";
import {LibStakingStorage} from "../libraries/LibStakingStorage.sol";

contract StakingAdminFacet {
    event RewardRateUpdated(uint256 oldRate, uint256 newRate);
    event LockPeriodUpdated(uint256 oldPeriod, uint256 newPeriod);
    event PenaltyRateUpdated(uint256 oldRate, uint256 newRate);

    function setRewardRate(uint256 newRate) external {
        LibDiamond.enforceIsContractOwner();
        _updateGlobalReward();

        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        uint256 oldRate = s.rewardRate;
        s.rewardRate = newRate;

        emit RewardRateUpdated(oldRate, newRate);
    }

    function setLockPeriod(uint256 newPeriod) external {
        LibDiamond.enforceIsContractOwner();

        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        uint256 oldPeriod = s.lockPeriod;
        s.lockPeriod = newPeriod;

        emit LockPeriodUpdated(oldPeriod, newPeriod);
    }

    function setPenaltyRate(uint256 newRate) external {
        LibDiamond.enforceIsContractOwner();
        require(newRate <= 10000, "Penalty rate too high");

        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        uint256 oldRate = s.penaltyRate;
        s.penaltyRate = newRate;

        emit PenaltyRateUpdated(oldRate, newRate);
    }

    function _updateGlobalReward() internal {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        if (s.totalStaked == 0) {
            s.lastUpdateTime = block.timestamp;
            return;
        }

        s.rewardPerTokenStored = s.rewardPerTokenStored + (((block.timestamp - s.lastUpdateTime) * s.rewardRate * 1e18) / s.totalStaked);
        s.lastUpdateTime = block.timestamp;
    }
}
