import { ethers } from "hardhat";

function getSelectors(contract: any): string[] {
  return contract.interface.fragments
    .filter((f: any) => f.type === "function")
    .map((f: any) => contract.interface.getFunction(f.name).selector);
}

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying with:", deployer.address);

  const DiamondCutFacet = await ethers.getContractFactory("DiamondCutFacet");
  const diamondCutFacet = await DiamondCutFacet.deploy();
  await diamondCutFacet.waitForDeployment();

  const Diamond = await ethers.getContractFactory("Diamond");
  const diamond = await Diamond.deploy(deployer.address, await diamondCutFacet.getAddress());
  await diamond.waitForDeployment();

  const LoupeFacet = await ethers.getContractFactory("DiamondLoupeFacet");
  const loupeFacet = await LoupeFacet.deploy();
  await loupeFacet.waitForDeployment();

  const OwnershipFacet = await ethers.getContractFactory("OwnershipFacet");
  const ownershipFacet = await OwnershipFacet.deploy();
  await ownershipFacet.waitForDeployment();

  const StakingFacet = await ethers.getContractFactory("StakingFacet");
  const stakingFacet = await StakingFacet.deploy();
  await stakingFacet.waitForDeployment();

  const StakingAdminFacet = await ethers.getContractFactory("StakingAdminFacet");
  const stakingAdminFacet = await StakingAdminFacet.deploy();
  await stakingAdminFacet.waitForDeployment();

  const StakingViewFacet = await ethers.getContractFactory("StakingViewFacet");
  const stakingViewFacet = await StakingViewFacet.deploy();
  await stakingViewFacet.waitForDeployment();

  const StakingFactoryFacet = await ethers.getContractFactory("StakingFactoryFacet");
  const stakingFactoryFacet = await StakingFactoryFacet.deploy();
  await stakingFactoryFacet.waitForDeployment();

  const StakingInit = await ethers.getContractFactory("StakingInit");
  const stakingInit = await StakingInit.deploy();
  await stakingInit.waitForDeployment();

  const cut = [
    {
      facetAddress: await loupeFacet.getAddress(),
      action: 0,
      functionSelectors: getSelectors(loupeFacet),
    },
    {
      facetAddress: await ownershipFacet.getAddress(),
      action: 0,
      functionSelectors: getSelectors(ownershipFacet),
    },
    {
      facetAddress: await stakingFacet.getAddress(),
      action: 0,
      functionSelectors: getSelectors(stakingFacet),
    },
    {
      facetAddress: await stakingAdminFacet.getAddress(),
      action: 0,
      functionSelectors: getSelectors(stakingAdminFacet),
    },
    {
      facetAddress: await stakingViewFacet.getAddress(),
      action: 0,
      functionSelectors: getSelectors(stakingViewFacet),
    },
    {
      facetAddress: await stakingFactoryFacet.getAddress(),
      action: 0,
      functionSelectors: getSelectors(stakingFactoryFacet),
    },
  ];

  const diamondCut = await ethers.getContractAt("DiamondCutFacet", await diamond.getAddress());

  const initCallData = stakingInit.interface.encodeFunctionData("init", [
    "0x0000000000000000000000000000000000000001", // staking token
    "0x0000000000000000000000000000000000000002", // reward token
    1n, // reward rate
    7n * 24n * 60n * 60n, // 7 days
    1000n, // 10%
  ]);

  const tx = await diamondCut.diamondCut(cut, await stakingInit.getAddress(), initCallData);
  await tx.wait();

  console.log("Diamond deployed:", await diamond.getAddress());
  console.log("DiamondCutFacet:", await diamondCutFacet.getAddress());
  console.log("DiamondLoupeFacet:", await loupeFacet.getAddress());
  console.log("OwnershipFacet:", await ownershipFacet.getAddress());
  console.log("StakingFacet:", await stakingFacet.getAddress());
  console.log("StakingAdminFacet:", await stakingAdminFacet.getAddress());
  console.log("StakingViewFacet:", await stakingViewFacet.getAddress());
  console.log("StakingFactoryFacet:", await stakingFactoryFacet.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
