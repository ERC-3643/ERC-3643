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

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { OnlyAdminCall, TREXGateway } from "contracts/factory/TREXGateway.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title AuthAdministrationFuzzTest
/// @notice Checks that every restricted function of ModularCompliance, the TREXFactory, the implementation authority
///  and the gateway refuses any caller without the role it requires: the owner, the bound token, or a gateway
///  admin.
/// @dev Each test takes a random caller from Forge and runs 2,000 times. `vm.assume` discards the callers that do
///  hold the role, and the zero address, which sends no transaction and which the agent lists reject. A test passes
///  when the call reverts with the role check's message. Starts from the suite of {TREXSuiteTest}: `deployer` owns
///  every contract, `tokenAgent` is agent of the token and of the identity registry.
contract AuthAdministrationFuzzTest is TREXSuiteTest {

    /// @dev The revert reasons of the role checks, as the contracts write them.
    bytes internal constant NOT_OWNER = "Ownable: caller is not the owner";
    bytes internal constant NOT_BOUND_TOKEN = "error : this address is not a token bound to the compliance contract";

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

    /// @dev A gateway owned by `deployer` that owns the suite's factory, with public deployments disabled.
    function _deployGateway() private returns (TREXGateway gateway) {
        vm.startPrank(deployer);
        gateway = new TREXGateway(address(trexFactory), false);
        trexFactory.transferOwnership(address(gateway));
        vm.stopPrank();
    }

    /// @dev An address array of one element.
    function _addresses(address _account) private pure returns (address[] memory accounts) {
        accounts = new address[](1);
        accounts[0] = _account;
    }

}
