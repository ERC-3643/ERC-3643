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

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { OnlyAdminCall, TREXGateway } from "contracts/factory/TREXGateway.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title Negative authorization fuzzing
/// @notice Every restricted entry point of the suite reverts for any caller that does not hold the role it requires:
///         the owner (`deployer`), an agent of the contract, the bound token, or a gateway admin. This guards the
///         role wiring against a modifier left out or a role check that accepts the wrong account.
contract AuthFuzzTest is TREXSuiteTest {

    bytes internal constant NOT_OWNER = "Ownable: caller is not the owner";
    bytes internal constant NOT_AGENT = "AgentRole: caller does not have the Agent role";
    bytes internal constant NOT_BOUND_TOKEN = "error : this address is not a token bound to the compliance contract";

    // ----- Token: agent -----

    function testFuzz_tokenMint_RevertWhen_CallerIsNotAnAgent(address _caller, address _to, uint256 _amount) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.mint(_to, _amount);
    }

    function testFuzz_tokenBatchMint_RevertWhen_CallerIsNotAnAgent(address _caller, address _to, uint256 _amount)
        public
    {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.batchMint(_addresses(_to), _uintArray(_amount));
    }

    function testFuzz_tokenBurn_RevertWhen_CallerIsNotAnAgent(address _caller, address _from, uint256 _amount) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.burn(_from, _amount);
    }

    function testFuzz_tokenForcedTransfer_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _from,
        address _to,
        uint256 _amount
    ) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.forcedTransfer(_from, _to, _amount);
    }

    function testFuzz_tokenPause_RevertWhen_CallerIsNotAnAgent(address _caller) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.pause();
    }

    function testFuzz_tokenUnpause_RevertWhen_CallerIsNotAnAgent(address _caller) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(tokenAgent);
        token.pause();

        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.unpause();
    }

    function testFuzz_tokenSetAddressFrozen_RevertWhen_CallerIsNotAnAgent(address _caller, address _user, bool _freeze)
        public
    {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.setAddressFrozen(_user, _freeze);
    }

    function testFuzz_tokenFreezePartialTokens_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _user,
        uint256 _amount
    ) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.freezePartialTokens(_user, _amount);
    }

    function testFuzz_tokenUnfreezePartialTokens_RevertWhen_CallerIsNotAnAgent(
        address _caller,
        address _user,
        uint256 _amount
    ) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.unfreezePartialTokens(_user, _amount);
    }

    function testFuzz_tokenRecoveryAddress_RevertWhen_CallerIsNotAnAgent(address _caller, address _newWallet) public {
        _assumeNotTokenAgent(_caller);
        vm.prank(_caller);
        vm.expectRevert(NOT_AGENT);
        token.recoveryAddress(bobWallet, _newWallet, address(bobIdentity));
    }

    // ----- Token: owner -----

    function testFuzz_tokenSetName_RevertWhen_CallerIsNotTheOwner(address _caller, string calldata _name) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setName(_name);
    }

    function testFuzz_tokenSetSymbol_RevertWhen_CallerIsNotTheOwner(address _caller, string calldata _symbol) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setSymbol(_symbol);
    }

    function testFuzz_tokenSetOnchainID_RevertWhen_CallerIsNotTheOwner(address _caller, address _onchainID) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setOnchainID(_onchainID);
    }

    function testFuzz_tokenSetIdentityRegistry_RevertWhen_CallerIsNotTheOwner(address _caller, address _registry)
        public
    {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setIdentityRegistry(_registry);
    }

    function testFuzz_tokenSetCompliance_RevertWhen_CallerIsNotTheOwner(address _caller, address _compliance) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.setCompliance(_compliance);
    }

    function testFuzz_tokenAddAgent_RevertWhen_CallerIsNotTheOwner(address _caller, address _agent) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.addAgent(_agent);
    }

    function testFuzz_tokenRemoveAgent_RevertWhen_CallerIsNotTheOwner(address _caller) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.removeAgent(tokenAgent);
    }

    function testFuzz_tokenTransferOwnership_RevertWhen_CallerIsNotTheOwner(address _caller, address _newOwner) public {
        vm.assume(_caller != deployer);
        vm.prank(_caller);
        vm.expectRevert(NOT_OWNER);
        token.transferOwnership(_newOwner);
    }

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
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuerContract, _uintArray(_topic));
        vm.expectRevert(NOT_OWNER);
        trustedIssuersRegistry.removeTrustedIssuer(claimIssuerContract);
        vm.stopPrank();
    }

    // ----- ModularCompliance -----

    function testFuzz_modularComplianceWrites_RevertWhen_CallerIsNotTheOwner(address _caller, address _module) public {
        ModularCompliance compliance = _deployModularComplianceProxy();
        vm.assume(_caller != deployer);

        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        compliance.addModule(_module);
        vm.expectRevert(NOT_OWNER);
        compliance.removeModule(_module);
        vm.expectRevert(NOT_OWNER);
        compliance.callModuleFunction("", _module);
        vm.stopPrank();
    }

    /// @dev Once a token is bound, only the owner can move the binding.
    function testFuzz_modularComplianceBinding_RevertWhen_CallerIsNeitherTheOwnerNorTheToken(
        address _caller,
        address _otherToken
    ) public {
        ModularCompliance compliance = _deployModularComplianceProxy();
        vm.prank(deployer);
        token.setCompliance(address(compliance));
        vm.assume(_caller != deployer && _caller != address(token));

        vm.startPrank(_caller);
        vm.expectRevert(bytes("only owner or token can call"));
        compliance.bindToken(_otherToken);
        vm.expectRevert(bytes("only owner or token can call"));
        compliance.unbindToken(address(token));
        vm.stopPrank();
    }

    function testFuzz_modularComplianceHooks_RevertWhen_CallerIsNotTheBoundToken(
        address _caller,
        address _from,
        address _to,
        uint256 _amount
    ) public {
        ModularCompliance compliance = _deployModularComplianceProxy();
        vm.prank(deployer);
        token.setCompliance(address(compliance));
        vm.assume(_caller != address(token));

        vm.startPrank(_caller);
        vm.expectRevert(NOT_BOUND_TOKEN);
        compliance.transferred(_from, _to, _amount);
        vm.expectRevert(NOT_BOUND_TOKEN);
        compliance.created(_to, _amount);
        vm.expectRevert(NOT_BOUND_TOKEN);
        compliance.destroyed(_from, _amount);
        vm.stopPrank();
    }

    // ----- TREXFactory and TREXImplementationAuthority -----

    function testFuzz_factoryWrites_RevertWhen_CallerIsNotTheOwner(address _caller, string calldata _salt) public {
        vm.assume(_caller != deployer);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(_caller, "Token name", "SYM");
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        trexFactory.deployTREXSuite(_salt, tokenDetails, claimDetails);
        vm.expectRevert(NOT_OWNER);
        trexFactory.recoverContractOwnership(address(token), _caller);
        vm.expectRevert(NOT_OWNER);
        trexFactory.setIdFactory(_caller);
        vm.expectRevert(NOT_OWNER);
        trexFactory.setImplementationAuthority(address(trexImplementationAuthority));
        vm.stopPrank();
    }

    function testFuzz_implementationAuthorityWrites_RevertWhen_CallerIsNotTheOwner(
        address _caller,
        uint8 _major,
        uint8 _minor,
        uint8 _patch
    ) public {
        vm.assume(_caller != deployer);

        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        trexImplementationAuthority.setTREXFactory(address(trexFactory));
        vm.expectRevert(NOT_OWNER);
        trexImplementationAuthority.setIAFactory(_caller);
        vm.expectRevert(NOT_OWNER);
        trexImplementationAuthority.addTREXVersion(_version(_major, _minor, _patch), _implementations());
        vm.expectRevert(NOT_OWNER);
        trexImplementationAuthority.useTREXVersion(_version(_major, _minor, _patch));
        vm.expectRevert(NOT_OWNER);
        trexImplementationAuthority.addAndUseTREXVersion(_version(_major, _minor, _patch), _implementations());
        vm.stopPrank();
    }

    // ----- TREXGateway -----

    function testFuzz_gatewayOwnerWrites_RevertWhen_CallerIsNotTheOwner(address _caller, uint256 _fee) public {
        TREXGateway gateway = _deployGateway();
        vm.assume(_caller != deployer);

        vm.startPrank(_caller);
        vm.expectRevert(NOT_OWNER);
        gateway.setFactory(address(trexFactory));
        vm.expectRevert(NOT_OWNER);
        gateway.setPublicDeploymentStatus(true);
        vm.expectRevert(NOT_OWNER);
        gateway.transferFactoryOwnership(_caller);
        vm.expectRevert(NOT_OWNER);
        gateway.enableDeploymentFee(true);
        vm.expectRevert(NOT_OWNER);
        gateway.setDeploymentFee(_fee, address(token), _caller);
        vm.stopPrank();
    }

    /// @dev The deployer list, the fee discounts and the IRS registrations are open to the owner and to its agents.
    function testFuzz_gatewayAdminWrites_RevertWhen_CallerIsNeitherTheOwnerNorAnAgent(
        address _caller,
        address _account,
        uint16 _discount
    ) public {
        TREXGateway gateway = _deployGateway();
        vm.prank(deployer);
        gateway.addAgent(tokenAgent);
        vm.assume(_caller != address(0) && _caller != deployer && !gateway.isAgent(_caller));

        vm.startPrank(_caller);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.addDeployer(_account);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchAddDeployer(_addresses(_account));
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.removeDeployer(_account);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchRemoveDeployer(_addresses(_account));
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.applyFeeDiscount(_account, _discount);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.registerIRS(address(identityRegistryStorage), _account);
        vm.stopPrank();
    }

    // ----- Helpers -----

    /// @dev No transaction comes from the zero address, and `isAgent` reverts on it (Roles rejects the zero address).
    function _assumeNotTokenAgent(address _caller) private view {
        vm.assume(_caller != address(0) && !token.isAgent(_caller));
    }

    /// @dev The registry's agents are `tokenAgent` and the token itself.
    function _assumeNotIdentityRegistryAgent(address _caller) private view {
        vm.assume(_caller != address(0) && !identityRegistry.isAgent(_caller));
    }

    /// @dev A gateway owned by `deployer` that owns the suite's factory, with public deployments disabled.
    function _deployGateway() private returns (TREXGateway gateway) {
        vm.startPrank(deployer);
        gateway = new TREXGateway(address(trexFactory), false);
        trexFactory.transferOwnership(address(gateway));
        vm.stopPrank();
    }

    function _addresses(address _account) private pure returns (address[] memory accounts) {
        accounts = new address[](1);
        accounts[0] = _account;
    }

}
