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
    ZeroAddress
} from "contracts/factory/TREXGateway.sol";
import { IdentityRegistryStorage } from "contracts/registry/implementation/IdentityRegistryStorage.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXGatewayTestBase } from "test/integration/helpers/TREXGatewayTestBase.sol";

/// @title TREXGatewayIRSAccessControlTest
/// @notice Tests who may deploy, through the gateway, a new token suite on an existing identity registry storage
///  (IRS): the storage that holds investors' identities and can be shared by several tokens.
/// @dev Starts from {TREXGatewayTestBase}, with public deployments on: anyone may deploy a suite for itself.
///
///  The rules: when the gateway deploys a suite with a fresh storage, it records the token owner as the owner of that
///  storage ("IRS owner"). Only the IRS owner, and the token owners it authorizes, may deploy new suites on it. The
///  factory keeps the Ownable ownership of the storage, which it needs to bind new registries to it.
///
///  In most tests Alice deploys "AliceToken" first, which gives her a storage of her own: `aliceStorage`.
contract TREXGatewayIRSAccessControlTest is TREXGatewayTestBase {

    /// @dev Copies of the events of ITREXGateway that the tests expect. Solidity 0.8.17 cannot emit an event declared
    ///  in another contract (`emit ITREXGateway.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event IRSRegistered(address indexed irs, address indexed irsOwner);
    event IRSOwnershipTransferred(address indexed irs, address indexed previousOwner, address indexed newOwner);
    event IRSUsageAuthorized(address indexed irs, address indexed tokenOwner);
    event IRSUsageRevoked(address indexed irs, address indexed tokenOwner);
    event IRSOwnershipRecovered(address indexed irs, address indexed newOwner);

    function setUp() public override {
        super.setUp();
        _allowPublicDeployments();
    }

    // ----- deployTREXSuite -----

    function test_deployTREXSuite_RegistersAFreshStorageWithTheTokenOwnerAsIRSOwner() public {
        // The storage's address comes from CREATE2: check the event's owner, not its storage.
        vm.expectEmit(false, true, false, false, address(gateway));
        emit IRSRegistered(address(0), aliceWallet);
        address aliceStorage = _deployAliceToken();

        assertEq(gateway.getIRSOwner(aliceStorage), aliceWallet, "IRS owner");
        assertTrue(gateway.isIRSUsageAuthorized(aliceStorage, aliceWallet), "alice may reuse her storage");
        assertFalse(gateway.isIRSUsageAuthorized(aliceStorage, bobWallet), "bob may not reuse alice's storage");
    }

    function test_deployTREXSuite_LetsTheIRSOwnerReuseTheStorageForASecondToken() public {
        address aliceStorage = _deployAliceToken();

        _deployThroughGateway(aliceWallet, "AliceToken2", aliceStorage);

        assertEq(_identityStorageOf(aliceWallet, "AliceToken2"), aliceStorage, "storage of the second token");
        assertEq(gateway.getIRSOwner(aliceStorage), aliceWallet, "the second deployment keeps the IRS owner");
    }

    /// @dev Without this check, any token owner could bind a registry to any storage the factory owns, and read or
    ///  write the identities of another issuer's investors.
    function test_deployTREXSuite_RevertWhen_AnotherTokenOwnerReusesAStorageTheyDoNotOwn() public {
        address aliceStorage = _deployAliceToken();
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsOnStorage(bobWallet, "BobToken", aliceStorage);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSUsageNotAuthorized.selector, aliceStorage, bobWallet));
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    /// @dev The suite's storage was deployed by hand, not through the gateway, so it has no IRS owner.
    function test_deployTREXSuite_RevertWhen_TheStorageIsNotRegistered() public {
        address existingStorage = address(identityRegistryStorage);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsOnStorage(bobWallet, "BobToken", existingStorage);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSNotRegistered.selector, existingStorage));
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    // ----- authorizeIRSUsage -----

    function test_authorizeIRSUsage_LetsAnotherTokenOwnerReuseTheStorage() public {
        address aliceStorage = _deployAliceToken();

        vm.expectEmit(address(gateway));
        emit IRSUsageAuthorized(aliceStorage, bobWallet);
        vm.prank(aliceWallet);
        gateway.authorizeIRSUsage(aliceStorage, bobWallet);

        _deployThroughGateway(bobWallet, "BobToken", aliceStorage);
        assertEq(_identityStorageOf(bobWallet, "BobToken"), aliceStorage, "bob's token uses alice's storage");
        assertEq(gateway.getIRSOwner(aliceStorage), aliceWallet, "sharing does not change the IRS owner");
    }

    function test_authorizeIRSUsage_RevertWhen_SenderIsNotTheIRSOwner() public {
        address aliceStorage = _deployAliceToken();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, aliceStorage));
        gateway.authorizeIRSUsage(aliceStorage, bobWallet);

        // The owner of the gateway is not the IRS owner either.
        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, aliceStorage));
        gateway.authorizeIRSUsage(aliceStorage, bobWallet);
    }

    function test_authorizeIRSUsage_RevertWhen_TheTokenOwnerIsTheZeroAddress() public {
        address aliceStorage = _deployAliceToken();

        vm.prank(aliceWallet);
        vm.expectRevert(ZeroAddress.selector);
        gateway.authorizeIRSUsage(aliceStorage, address(0));
    }

    function test_authorizeIRSUsage_RevertWhen_UsageIsAlreadyAuthorized() public {
        address aliceStorage = _deployAliceToken();
        vm.startPrank(aliceWallet);
        gateway.authorizeIRSUsage(aliceStorage, bobWallet);

        vm.expectRevert(abi.encodeWithSelector(IRSUsageAlreadyAuthorized.selector, aliceStorage, bobWallet));
        gateway.authorizeIRSUsage(aliceStorage, bobWallet);
        vm.stopPrank();
    }

    // ----- revokeIRSUsage -----

    function test_revokeIRSUsage_StopsTheTokenOwnerFromReusingTheStorage() public {
        address aliceStorage = _deployAliceToken();
        vm.startPrank(aliceWallet);
        gateway.authorizeIRSUsage(aliceStorage, bobWallet);

        vm.expectEmit(address(gateway));
        emit IRSUsageRevoked(aliceStorage, bobWallet);
        gateway.revokeIRSUsage(aliceStorage, bobWallet);
        vm.stopPrank();

        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsOnStorage(bobWallet, "BobToken", aliceStorage);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSUsageNotAuthorized.selector, aliceStorage, bobWallet));
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    function test_revokeIRSUsage_RevertWhen_UsageIsNotAuthorized() public {
        address aliceStorage = _deployAliceToken();

        vm.prank(aliceWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSUsageNotAuthorized.selector, aliceStorage, bobWallet));
        gateway.revokeIRSUsage(aliceStorage, bobWallet);
    }

    // ----- transferIRSOwnership -----

    function test_transferIRSOwnership_HandsTheSharingRulesToTheNewOwner() public {
        address aliceStorage = _deployAliceToken();

        vm.expectEmit(address(gateway));
        emit IRSOwnershipTransferred(aliceStorage, aliceWallet, bobWallet);
        vm.prank(aliceWallet);
        gateway.transferIRSOwnership(aliceStorage, bobWallet);

        assertEq(gateway.getIRSOwner(aliceStorage), bobWallet, "IRS owner");
        vm.prank(aliceWallet);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, aliceStorage));
        gateway.authorizeIRSUsage(aliceStorage, aliceWallet);
        // The new IRS owner may now deploy on the storage.
        _deployThroughGateway(bobWallet, "BobToken", aliceStorage);
    }

    function test_transferIRSOwnership_RevertWhen_SenderIsNotTheIRSOwner() public {
        address aliceStorage = _deployAliceToken();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, aliceStorage));
        gateway.transferIRSOwnership(aliceStorage, bobWallet);
    }

    function test_transferIRSOwnership_RevertWhen_NewOwnerIsTheZeroAddress() public {
        address aliceStorage = _deployAliceToken();

        vm.prank(aliceWallet);
        vm.expectRevert(ZeroAddress.selector);
        gateway.transferIRSOwnership(aliceStorage, address(0));
    }

    // ----- recoverIRSOwnership -----

    /// @dev Moves the Ownable ownership of the storage from the factory to the IRS owner.
    function test_recoverIRSOwnership_TransfersTheStorageFromTheFactoryToTheIRSOwner() public {
        address aliceStorage = _deployAliceToken();
        assertEq(IdentityRegistryStorage(aliceStorage).owner(), address(trexFactory), "the factory owns the storage");

        vm.expectEmit(address(gateway));
        emit IRSOwnershipRecovered(aliceStorage, aliceWallet);
        vm.prank(aliceWallet);
        gateway.recoverIRSOwnership(aliceStorage);

        assertEq(IdentityRegistryStorage(aliceStorage).owner(), aliceWallet, "alice owns the storage");
    }

    /// @dev Once the factory no longer owns the storage, it cannot bind registries to it. Handing the storage back to
    ///  the factory allows new deployments again: the IRS registration was kept.
    function test_recoverIRSOwnership_BlocksNewDeploymentsUntilTheFactoryOwnsTheStorageAgain() public {
        address aliceStorage = _deployAliceToken();
        vm.prank(aliceWallet);
        gateway.recoverIRSOwnership(aliceStorage);

        ITREXFactory.TokenDetails memory secondToken = _tokenDetailsOnStorage(aliceWallet, "AliceToken2", aliceStorage);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.prank(aliceWallet);
        vm.expectRevert(abi.encodeWithSelector(IRSNotOwnedByFactory.selector, aliceStorage));
        gateway.deployTREXSuite(secondToken, claimDetails);

        vm.prank(aliceWallet);
        IdentityRegistryStorage(aliceStorage).transferOwnership(address(trexFactory));
        _deployThroughGateway(aliceWallet, "AliceToken2", aliceStorage);
    }

    function test_recoverIRSOwnership_RevertWhen_SenderIsNotTheIRSOwner() public {
        address aliceStorage = _deployAliceToken();

        vm.prank(bobWallet);
        vm.expectRevert(abi.encodeWithSelector(OnlyIRSOwnerCall.selector, aliceStorage));
        gateway.recoverIRSOwnership(aliceStorage);
    }

    // ----- registerIRS -----

    /// @dev For a storage deployed before the gateway kept track of IRS owners: an admin records its owner, once the
    ///  factory owns the storage.
    function test_registerIRS_AdminRegistersAnExistingStorageOwnedByTheFactory() public {
        address existingStorage = _handSuiteStorageToTheFactory();

        vm.expectEmit(address(gateway));
        emit IRSRegistered(existingStorage, bobWallet);
        vm.prank(gatewayAgent);
        gateway.registerIRS(existingStorage, bobWallet);

        _deployThroughGateway(bobWallet, "BobToken", existingStorage);
        assertEq(_identityStorageOf(bobWallet, "BobToken"), existingStorage, "storage of bob's token");
    }

    function test_registerIRS_RevertWhen_SenderIsNotAnAdmin() public {
        address existingStorage = _handSuiteStorageToTheFactory();

        vm.prank(bobWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.registerIRS(existingStorage, bobWallet);
    }

    function test_registerIRS_RevertWhen_AnArgumentIsTheZeroAddress() public {
        vm.startPrank(deployer);
        vm.expectRevert(ZeroAddress.selector);
        gateway.registerIRS(address(0), bobWallet);

        vm.expectRevert(ZeroAddress.selector);
        gateway.registerIRS(address(identityRegistryStorage), address(0));
        vm.stopPrank();
    }

    function test_registerIRS_RevertWhen_TheStorageIsAlreadyRegistered() public {
        address existingStorage = _handSuiteStorageToTheFactory();
        vm.startPrank(deployer);
        gateway.registerIRS(existingStorage, bobWallet);

        vm.expectRevert(abi.encodeWithSelector(IRSAlreadyRegistered.selector, existingStorage));
        gateway.registerIRS(existingStorage, bobWallet);
        vm.stopPrank();
    }

    function test_registerIRS_RevertWhen_TheStorageIsNotOwnedByTheFactory() public {
        address existingStorage = address(identityRegistryStorage);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(IRSNotOwnedByFactory.selector, existingStorage));
        gateway.registerIRS(existingStorage, bobWallet);
    }

    // ----- isIRSUsageAuthorized -----

    /// @dev An unregistered storage has an empty IRS owner, which must not make the zero address look authorized.
    function test_isIRSUsageAuthorized_ReturnsFalse_ForAnUnregisteredStorage() public {
        address unregisteredStorage = address(identityRegistryStorage);

        assertEq(gateway.getIRSOwner(unregisteredStorage), address(0), "no IRS owner");
        assertFalse(gateway.isIRSUsageAuthorized(unregisteredStorage, aliceWallet), "alice");
        assertFalse(gateway.isIRSUsageAuthorized(unregisteredStorage, address(0)), "zero address");
        assertFalse(gateway.isIRSUsageAuthorized(makeAddr("randomStorage"), address(0)), "random storage");
        assertFalse(gateway.isIRSUsageAuthorized(address(0), address(0)), "zero storage, zero address");
    }

    function test_isIRSUsageAuthorized_ReturnsFalse_ForTheZeroAddressOnceTheStorageIsRegistered() public {
        address aliceStorage = _deployAliceToken();

        assertTrue(gateway.isIRSUsageAuthorized(aliceStorage, aliceWallet), "alice owns the storage");
        assertFalse(gateway.isIRSUsageAuthorized(aliceStorage, address(0)), "zero address");
    }

    /// @dev Recovering the storage does not clear its IRS registration.
    function test_isIRSUsageAuthorized_ReturnsFalse_ForTheZeroAddressAfterTheStorageIsRecovered() public {
        address aliceStorage = _deployAliceToken();
        vm.prank(aliceWallet);
        gateway.recoverIRSOwnership(aliceStorage);

        assertEq(gateway.getIRSOwner(aliceStorage), aliceWallet, "IRS owner");
        assertTrue(gateway.isIRSUsageAuthorized(aliceStorage, aliceWallet), "alice");
        assertFalse(gateway.isIRSUsageAuthorized(aliceStorage, address(0)), "zero address");
    }

    // ----- Helpers -----

    /// @dev Alice deploys "AliceToken" for herself on a fresh storage, which the gateway registers as hers.
    function _deployAliceToken() private returns (address aliceStorage) {
        _deployThroughGateway(aliceWallet, "AliceToken", address(0));
        aliceStorage = _identityStorageOf(aliceWallet, "AliceToken");
    }

    /// @dev `_owner` deploys through the gateway, for itself, a suite named `_name` on `_identityStorage`, or on a
    ///  fresh storage when `_identityStorage` is the zero address.
    function _deployThroughGateway(address _owner, string memory _name, address _identityStorage) private {
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetailsOnStorage(_owner, _name, _identityStorage);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.prank(_owner);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    /// @dev Token details for a suite named `_name`, owned by `_owner`, on `_identityStorage` (zero: a fresh one).
    function _tokenDetailsOnStorage(address _owner, string memory _name, address _identityStorage)
        private
        pure
        returns (ITREXFactory.TokenDetails memory tokenDetails)
    {
        tokenDetails = _tokenDetails(_owner, _name, "SYM");
        tokenDetails.irs = _identityStorage;
    }

    /// @dev The identity registry storage of the suite the gateway deployed for `_owner` and `_name`. The gateway
    ///  uses the owner's address followed by the name as the factory salt.
    function _identityStorageOf(address _owner, string memory _name) private view returns (address) {
        string memory salt = string.concat(Strings.toHexString(_owner), _name);
        Token deployedToken = Token(trexFactory.getToken(salt));
        return address(deployedToken.identityRegistry().identityStorage());
    }

    /// @dev Gives the factory the ownership of the suite's storage, deployed by hand in {TREXSuiteTest}, and returns
    ///  it: the state of a storage deployed before the gateway kept track of IRS owners.
    function _handSuiteStorageToTheFactory() private returns (address existingStorage) {
        existingStorage = address(identityRegistryStorage);
        vm.prank(deployer);
        identityRegistryStorage.transferOwnership(address(trexFactory));
    }

}
