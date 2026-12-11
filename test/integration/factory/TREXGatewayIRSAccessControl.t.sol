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

import { Vm } from "@forge-std/Vm.sol";
import { Strings } from "@openzeppelin/contracts/utils/Strings.sol";

import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import {
    IRSAlreadyRegistered,
    IRSNotOwnedByFactory,
    IRSNotRegistered,
    IRSUsageAlreadyAuthorized,
    IRSUsageNotAuthorized,
    OnlyAdminCall,
    OnlyIRSOwnerCall,
    TREXGateway,
    ZeroAddress
} from "contracts/factory/TREXGateway.sol";
import { IdentityRegistryStorage } from "contracts/registry/implementation/IdentityRegistryStorage.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @dev Who may bind a new identity registry to an existing identity registry storage (IRS) through the gateway.
contract TREXGatewayIRSAccessControlTest is TREXSuiteTest {

    /// @dev Mirror ITREXGateway: solc 0.8.17 cannot emit an event through its interface name.
    event IRSRegistered(address indexed irs, address indexed irsOwner);
    event IRSOwnershipTransferred(address indexed irs, address indexed previousOwner, address indexed newOwner);
    event IRSUsageAuthorized(address indexed irs, address indexed tokenOwner);
    event IRSUsageRevoked(address indexed irs, address indexed tokenOwner);
    event IRSOwnershipRecovered(address indexed irs, address indexed newOwner);

    /// @dev Public deployments enabled: anyone can deploy a suite for themselves.
    TREXGateway internal gateway;

    function setUp() public override {
        super.setUp();
        vm.startPrank(deployer);
        gateway = new TREXGateway(address(trexFactory), true);
        trexFactory.transferOwnership(address(gateway));
        vm.stopPrank();
    }

    function test_deployTREXSuite_RegistersAFreshIRSWithTheTokenOwnerAsIRSOwner() public {
        vm.recordLogs();
        _deployThroughGateway(aliceWallet, "AliceToken", address(0));
        Vm.Log[] memory logs = vm.getRecordedLogs();
        address irs = _irsOf(aliceWallet, "AliceToken");

        assertTrue(_hasIRSRegistered(logs, irs, aliceWallet), "IRSRegistered(irs, alice) should be emitted");
        assertEq(gateway.getIRSOwner(irs), aliceWallet, "IRS owner");
        assertTrue(gateway.isIRSUsageAuthorized(irs, aliceWallet), "alice may reuse her IRS");
        assertFalse(gateway.isIRSUsageAuthorized(irs, bobWallet), "bob may not reuse alice's IRS");
    }

    /// @dev The issue the IRS registration fixes: any token owner could bind to any IRS the factory owns.
    function test_deployTREXSuite_RevertWhen_AnotherTokenOwnerReusesAnIRSTheyDoNotOwn() public {
        address irs = _deployAliceToken();
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsWithIRS(bobWallet, "BobToken", irs);
        tokenDetails.irAgents = new address[](1);
        tokenDetails.irAgents[0] = bobWallet;
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSUsageNotAuthorized.selector, irs, bobWallet));
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_LetsTheIRSOwnerReuseTheirIRSForASecondToken() public {
        address irs = _deployAliceToken();

        _deployThroughGateway(aliceWallet, "AliceToken2", irs);

        assertEq(_irsOf(aliceWallet, "AliceToken2"), irs, "second token uses the same IRS");
        assertEq(gateway.getIRSOwner(irs), aliceWallet, "the second deployment keeps the IRS owner");
    }

    function test_deployTREXSuite_RevertWhen_TheIRSIsNotRegistered() public {
        address legacyIrs = address(identityRegistryStorage);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsWithIRS(bobWallet, "BobToken", legacyIrs);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSNotRegistered.selector, legacyIrs));
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    // ----- authorizeIRSUsage / revokeIRSUsage -----

    function test_authorizeIRSUsage_RevertWhen_SenderIsNotTheIRSOwner() public {
        address irs = _deployAliceToken();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, irs));
        gateway.authorizeIRSUsage(irs, bobWallet);

        // The owner of the gateway is not the IRS owner either.
        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, irs));
        gateway.authorizeIRSUsage(irs, bobWallet);
    }

    function test_authorizeIRSUsage_RevertWhen_TheTokenOwnerIsTheZeroAddress() public {
        address irs = _deployAliceToken();

        vm.prank(aliceWallet);
        vm.expectRevert(ZeroAddress.selector);
        gateway.authorizeIRSUsage(irs, address(0));
    }

    function test_authorizeIRSUsage_LetsTheTokenOwnerReuseTheIRSUntilRevoked() public {
        address irs = _deployAliceToken();

        vm.startPrank(aliceWallet);
        vm.expectEmit(address(gateway));
        emit IRSUsageAuthorized(irs, bobWallet);
        gateway.authorizeIRSUsage(irs, bobWallet);

        vm.expectRevert(abi.encodeWithSelector(IRSUsageAlreadyAuthorized.selector, irs, bobWallet));
        gateway.authorizeIRSUsage(irs, bobWallet);
        vm.stopPrank();
        assertTrue(gateway.isIRSUsageAuthorized(irs, bobWallet), "bob may reuse the IRS");

        _deployThroughGateway(bobWallet, "BobToken", irs);
        assertEq(_irsOf(bobWallet, "BobToken"), irs, "bob's token uses alice's IRS");
        assertEq(gateway.getIRSOwner(irs), aliceWallet, "sharing does not transfer the IRS ownership");

        vm.startPrank(aliceWallet);
        vm.expectEmit(address(gateway));
        emit IRSUsageRevoked(irs, bobWallet);
        gateway.revokeIRSUsage(irs, bobWallet);

        vm.expectRevert(abi.encodeWithSelector(IRSUsageNotAuthorized.selector, irs, bobWallet));
        gateway.revokeIRSUsage(irs, bobWallet);
        vm.stopPrank();

        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsWithIRS(bobWallet, "BobToken2", irs);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSUsageNotAuthorized.selector, irs, bobWallet));
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    // ----- transferIRSOwnership -----

    function test_transferIRSOwnership_MovesControlOfTheIRSSharingRules() public {
        address irs = _deployAliceToken();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, irs));
        gateway.transferIRSOwnership(irs, bobWallet);

        vm.startPrank(aliceWallet);
        vm.expectRevert(ZeroAddress.selector);
        gateway.transferIRSOwnership(irs, address(0));

        vm.expectEmit(address(gateway));
        emit IRSOwnershipTransferred(irs, aliceWallet, bobWallet);
        gateway.transferIRSOwnership(irs, bobWallet);
        assertEq(gateway.getIRSOwner(irs), bobWallet, "IRS owner");

        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, irs));
        gateway.authorizeIRSUsage(irs, aliceWallet);
        vm.stopPrank();

        _deployThroughGateway(bobWallet, "BobToken", irs);
    }

    // ----- recoverIRSOwnership -----

    /// @dev Moves the Ownable ownership of the IRS from the factory to the IRS owner; the factory can then no longer
    ///  bind registries to it, until the ownership is handed back.
    function test_recoverIRSOwnership_TransfersTheIRSFromTheFactoryToTheIRSOwner() public {
        address irs = _deployAliceToken();
        IdentityRegistryStorage irsContract = IdentityRegistryStorage(irs);
        assertEq(irsContract.owner(), address(trexFactory), "the factory owns the IRS");

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, irs));
        gateway.recoverIRSOwnership(irs);

        vm.expectEmit(address(gateway));
        emit IRSOwnershipRecovered(irs, aliceWallet);
        vm.prank(aliceWallet);
        gateway.recoverIRSOwnership(irs);
        assertEq(irsContract.owner(), aliceWallet, "alice owns the IRS");

        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsWithIRS(aliceWallet, "AliceToken2", irs);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.prank(aliceWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSNotOwnedByFactory.selector, irs));
        gateway.deployTREXSuite(tokenDetails, claimDetails);

        // Handing the ownership back to the factory allows the reuse again: the registration was kept.
        vm.prank(aliceWallet);
        irsContract.transferOwnership(address(trexFactory));
        _deployThroughGateway(aliceWallet, "AliceToken2", irs);
    }

    // ----- registerIRS -----

    /// @dev Onboarding of an IRS deployed before the gateway kept track of IRS owners.
    function test_registerIRS_AdminRegistersAnExistingIRSOwnedByTheFactory() public {
        address legacyIrs = address(identityRegistryStorage);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(IRSNotOwnedByFactory.selector, legacyIrs));
        gateway.registerIRS(legacyIrs, bobWallet);

        vm.prank(deployer);
        identityRegistryStorage.transferOwnership(address(trexFactory));

        vm.prank(bobWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.registerIRS(legacyIrs, bobWallet);

        vm.startPrank(deployer);
        vm.expectEmit(address(gateway));
        emit IRSRegistered(legacyIrs, bobWallet);
        gateway.registerIRS(legacyIrs, bobWallet);

        vm.expectRevert(abi.encodeWithSelector(IRSAlreadyRegistered.selector, legacyIrs));
        gateway.registerIRS(legacyIrs, bobWallet);
        vm.stopPrank();

        _deployThroughGateway(bobWallet, "BobToken", legacyIrs);
        assertEq(_irsOf(bobWallet, "BobToken"), legacyIrs, "bob's token uses the registered IRS");
    }

    function test_registerIRS_RevertWhen_AnArgumentIsTheZeroAddress() public {
        vm.startPrank(deployer);
        vm.expectRevert(ZeroAddress.selector);
        gateway.registerIRS(address(0), bobWallet);

        vm.expectRevert(ZeroAddress.selector);
        gateway.registerIRS(address(identityRegistryStorage), address(0));
        vm.stopPrank();
    }

    // ----- isIRSUsageAuthorized -----

    function test_isIRSUsageAuthorized_ReturnsFalse_ForAnUnregisteredIRS() public {
        // Never registered nor deployed through the gateway, so its owner slot is still empty.
        address unregisteredIrs = address(identityRegistryStorage);

        assertEq(gateway.getIRSOwner(unregisteredIrs), address(0), "no IRS owner");
        assertFalse(gateway.isIRSUsageAuthorized(unregisteredIrs, aliceWallet), "alice");
        // An empty owner slot must not make the zero address look authorized.
        assertFalse(gateway.isIRSUsageAuthorized(unregisteredIrs, address(0)), "zero address");
        assertFalse(gateway.isIRSUsageAuthorized(makeAddr("randomIrs"), address(0)), "random IRS, zero address");
        assertFalse(gateway.isIRSUsageAuthorized(address(0), address(0)), "zero IRS, zero address");
    }

    function test_isIRSUsageAuthorized_ReturnsFalse_ForTheZeroAddressOnceTheIRSIsRegistered() public {
        address irs = _deployAliceToken();

        assertTrue(gateway.isIRSUsageAuthorized(irs, aliceWallet), "alice owns the IRS");
        // Registered now, but the zero address is neither the owner nor an authorized user.
        assertFalse(gateway.isIRSUsageAuthorized(irs, address(0)), "zero address");
    }

    function test_isIRSUsageAuthorized_ReturnsFalse_ForTheZeroAddressAfterTheIRSOwnershipIsRecovered() public {
        address irs = _deployAliceToken();

        // Recovering does not clear the registration, so the guard still holds.
        vm.prank(aliceWallet);
        gateway.recoverIRSOwnership(irs);

        assertEq(gateway.getIRSOwner(irs), aliceWallet, "IRS owner");
        assertFalse(gateway.isIRSUsageAuthorized(irs, address(0)), "zero address");
        assertTrue(gateway.isIRSUsageAuthorized(irs, aliceWallet), "alice");
    }

    // ----- Helpers -----

    /// @dev Alice deploys "AliceToken" for herself with a fresh IRS, which the gateway registers as hers.
    function _deployAliceToken() private returns (address irs) {
        _deployThroughGateway(aliceWallet, "AliceToken", address(0));
        irs = _irsOf(aliceWallet, "AliceToken");
    }

    /// @dev `_owner` deploys through the gateway, for themselves, a suite named `_name` on `_irs`, or on a fresh IRS
    ///  when `_irs` is the zero address.
    function _deployThroughGateway(address _owner, string memory _name, address _irs) private {
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsWithIRS(_owner, _name, _irs);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.prank(_owner);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    /// @dev The symbol is the first four letters of the name, in capitals ("AliceToken" -> "ALIC").
    function _tokenDetailsWithIRS(address _owner, string memory _name, address _irs)
        private
        pure
        returns (ITREXFactory.TokenDetails memory tokenDetails)
    {
        tokenDetails = _tokenDetails(_owner, _name, _symbolOf(_name));
        tokenDetails.irs = _irs;
    }

    /// @dev IRS of the suite the gateway deployed for `_owner` and `_name`, found from the gateway's salt.
    function _irsOf(address _owner, string memory _name) private view returns (address) {
        string memory salt = string.concat(Strings.toHexString(_owner), _name);
        Token deployedToken = Token(trexFactory.getToken(salt));
        return address(deployedToken.identityRegistry().identityStorage());
    }

    function _hasIRSRegistered(Vm.Log[] memory _logs, address _irs, address _irsOwner) private view returns (bool) {
        for (uint256 i = 0; i < _logs.length; ++i) {
            if (
                _logs[i].emitter == address(gateway) && _logs[i].topics[0] == IRSRegistered.selector
                    && _logs[i].topics[1] == bytes32(uint256(uint160(_irs)))
                    && _logs[i].topics[2] == bytes32(uint256(uint160(_irsOwner)))
            ) {
                return true;
            }
        }
        return false;
    }

    function _symbolOf(string memory _name) private pure returns (string memory) {
        bytes memory symbol = new bytes(4);
        for (uint256 i = 0; i < 4; ++i) {
            bytes1 letter = bytes(_name)[i];
            bool isLowerCase = letter >= "a" && letter <= "z";
            symbol[i] = isLowerCase ? bytes1(uint8(letter) - 32) : letter;
        }
        return string(symbol);
    }

}
