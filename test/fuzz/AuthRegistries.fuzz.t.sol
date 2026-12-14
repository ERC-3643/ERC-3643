// SPDX-License-Identifier: GPL-3.0
//
//                                             :+#####%%%%%%%%%%%%%%+
//                                         .-*@@@%+.:+%@@@@@%%#***%@@%=
//                                     :=*%@@@#=.      :#@@%       *@@@%=
//                       .-+*%@%*-.:+%@@@@@@+.     -*+:  .=#.       :%@@@%-
//                   :=*@@@@%%@@@@@@@@@%@@@-   .=#@@@%@%=             =@@@@#.
//             -=+#%@@%#*=:.  :%@@@@%.   -*@@#*@@@@@@@#=:-              *@@@@+
//            =@@%=:.     :=:   *@@@@@%#-   =%*%@@@@#+-.        =+       :%@@@%-
//           -@@%.     .+@@@     =+=-.         @@#-           +@@@%-       =@@@@%:
//          :@@@.    .+@@#%:                   :    .=*=-::.-%@@@+*@@=       +@@@@#.
//          %@@:    +@%%*                         =%@@@@@@@@@@@#.  .*@%-       +@@@@*.
//         #@@=                                .+@@@@%:=*@@@@@-      :%@%:      .*@@@@+
//        *@@*                                +@@@#-@@%-:%@@*          +@@#.      :%@@@@-
//       -@@%           .:-=++*##%%%@@@@@@@@@@@@*. :@+.@@@%:            .#@@+       =@@@@#:
//      .@@@*-+*#%%%@@@@@@@@@@@@@@@@%%#**@@%@@@.   *@=*@@#                :#@%=      .#@@@@#-
//      -%@@@@@@@@@@@@@@@*+==-:-@@@=    *@# .#@*-=*@@@@%=                 -%@@@*       =@@@@@%-
//         -+%@@@#.   %@%%=   -@@:+@: -@@*    *@@*-::                   -%@@%=.         .*@@@@@#
//            *@@@*  +@* *@@##@@-  #@*@@+    -@@=          .         :+@@@#:           .-+@@@%+-
//             +@@@%*@@:..=@@@@*   .@@@*   .#@#.       .=+-       .=%@@@*.         :+#@@@@*=:
//              =@@@@%@@@@@@@@@@@@@@@@@@@@@@%-      :+#*.       :*@@@%=.       .=#@@@@%+:
//               .%@@=                 .....    .=#@@+.       .#@@@*:       -*%@@@@%+.
//                 +@@#+===---:::...         .=%@@*-         +@@@+.      -*@@@@@%+.
//                  -@@@@@@@@@@@@@@@@@@@@@@%@@@@=          -@@@+      -#@@@@@#=.
//                    ..:::---===+++***###%%%@@@#-       .#@@+     -*@@@@@#=.
//                                           @@@@@@+.   +@@*.   .+@@@@@%=.
//                                          -@@@@@=   =@@%:   -#@@@@%+.
//                                          +@@@@@. =@@@=  .+@@@@@*:
//                                          #@@@@#:%@@#. :*@@@@#-
//                                          @@@@@%@@@= :#@@@@+.
//                                         :@@@@@@@#.:#@@@%-
//                                         +@@@@@@-.*@@@*:
//                                         #@@@@#.=@@@+.
//                                         @@@@+-%@%=
//                                        :@@@#%@%=
//                                        +@@@@%-
//                                        :#%%=
//

pragma solidity 0.8.17;

import { IClaimIssuer } from "@onchain-id/solidity/contracts/interface/IClaimIssuer.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title AuthRegistriesFuzzTest
/// @notice Checks that every restricted function of the identity registry, its storage, the claim topics registry
///  and the trusted issuers registry refuses any caller without the role it requires.
/// @dev Each test takes a random caller from Forge and runs 2,000 times. `vm.assume` discards the callers that do
///  hold the role, and the zero address, which sends no transaction and which the agent lists reject. A test passes
///  when the call reverts with the role check's message. Starts from the suite of {TREXSuiteTest}: `deployer` owns
///  every contract, `tokenAgent` is agent of the token and of the identity registry.
contract AuthRegistriesFuzzTest is TREXSuiteTest {

    /// @dev The revert reasons of the role checks, as the contracts write them.
    bytes internal constant NOT_OWNER = "Ownable: caller is not the owner";
    bytes internal constant NOT_AGENT = "AgentRole: caller does not have the Agent role";

    // ----- IdentityRegistry -----

    function testFuzz_identityRegistryRegisterIdentity_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _wallet,
        uint16 _country
    ) public {
        _assumeNotIdentityRegistryAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        identityRegistry.registerIdentity(_wallet, charlieIdentity, _country);
    }

    function testFuzz_identityRegistryBatchRegisterIdentity_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _wallet,
        uint16 _country
    ) public {
        _assumeNotIdentityRegistryAgent(_caller);
        IIdentity[] memory identities = new IIdentity[](1);
        identities[0] = charlieIdentity;
        uint16[] memory countries = new uint16[](1);
        countries[0] = _country;

        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        identityRegistry.batchRegisterIdentity(_addresses(_wallet), identities, countries);
    }

    function testFuzz_identityRegistryUpdateIdentity_RevertWhen_CallerIsNotAnAgent(address _caller) public {
        _assumeNotIdentityRegistryAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        identityRegistry.updateIdentity(aliceWallet, charlieIdentity);
    }

    function testFuzz_identityRegistryUpdateCountry_RevertWhen_CallerIsNotAnAgent(address _caller, uint16 _country)
        public
    {
        _assumeNotIdentityRegistryAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        identityRegistry.updateCountry(aliceWallet, _country);
    }

    function testFuzz_identityRegistryDeleteIdentity_RevertWhen_CallerIsNotAnAgent(address _caller) public {
        _assumeNotIdentityRegistryAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        identityRegistry.deleteIdentity(aliceWallet);
    }

    function testFuzz_identityRegistrySetters_RevertWhen_CallerIsNotTheOwner(address _caller, address _registry)
        public
    {
        vm.assume(_caller != deployer);
        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        identityRegistry.setIdentityRegistryStorage(_registry);
        vm.expectRevert(NOT_OWNER);
        identityRegistry.setClaimTopicsRegistry(_registry);
        vm.expectRevert(NOT_OWNER);
        identityRegistry.setTrustedIssuersRegistry(_registry);
        vm.stopPrank();
    }

    // ----- IdentityRegistryStorage -----

    function testFuzz_identityRegistryStorageWrites_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _wallet,
        uint16 _country
    ) public {
        vm.assume(_caller != address(0) && !identityRegistryStorage.isAgent(_caller));
        vm.startPrank(_caller);
        vm.expectRevert(NOT_AGENT);
        identityRegistryStorage.addIdentityToStorage(_wallet, charlieIdentity, _country);
        vm.expectRevert(NOT_AGENT);
        identityRegistryStorage.modifyStoredIdentity(aliceWallet, charlieIdentity);
        vm.expectRevert(NOT_AGENT);
        identityRegistryStorage.modifyStoredInvestorCountry(aliceWallet, _country);
        vm.expectRevert(NOT_AGENT);
        identityRegistryStorage.removeIdentityFromStorage(aliceWallet);
        vm.stopPrank();
    }

    /// @dev Neither function carries a modifier: both reach `addAgent` / `removeAgent`, which are owner-only.
    function testFuzz_identityRegistryStorageBinding_RevertWhen_CallerIsNotTheOwner(address _caller, address _registry)
        public
    {
        vm.assume(_caller != deployer && _registry != address(0));
        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        identityRegistryStorage.bindIdentityRegistry(_registry);
        vm.expectRevert(NOT_OWNER);
        identityRegistryStorage.unbindIdentityRegistry(address(identityRegistry));
        vm.stopPrank();
    }

    // ----- ClaimTopicsRegistry and TrustedIssuersRegistry -----

    function testFuzz_claimTopicsRegistryWrites_RevertWhen_CallerIsNotTheOwner(address _caller, uint256 _topic) public {
        vm.assume(_caller != deployer);
        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        claimTopicsRegistry.addClaimTopic(_topic);
        vm.expectRevert(NOT_OWNER);
        claimTopicsRegistry.removeClaimTopic(CLAIM_TOPIC);
        vm.stopPrank();
    }

    function testFuzz_trustedIssuersRegistryWrites_RevertWhen_CallerIsNotTheOwner(
        address _caller,
        address _issuer,
        uint256 _topic
    ) public {
        vm.assume(_caller != deployer);
        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(_issuer), _uintArray(_topic));
        vm.expectRevert(NOT_OWNER);
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuer, _uintArray(_topic));
        vm.expectRevert(NOT_OWNER);
        trustedIssuersRegistry.removeTrustedIssuer(claimIssuer);
        vm.stopPrank();
    }

    // ----- Helpers -----

    /// @dev The registry's agents are `tokenAgent` and the token itself.
    function _assumeNotIdentityRegistryAgent(address _caller) private view {
        vm.assume(_caller != address(0) && !identityRegistry.isAgent(_caller));
    }

    /// @dev An address array of one element.
    function _addresses(address _account) private pure returns (address[] memory accounts) {
        accounts = new address[](1);
        accounts[0] = _account;
    }

}
