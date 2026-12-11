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

import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title IdentityRegistryStorageTest
/// @notice Tests the storage behind identity registries: the identity and country stored per wallet, and the
///  registries bound to the storage.
/// @dev Starts from the suite of {TREXSuiteTest}: `deployer` owns the storage, the suite's identity registry is bound
///  to it, and Alice and Bob are stored. Binding a registry makes it an agent of the storage, which is how registries
///  write to it. The tests call the storage directly, so `setUp` also makes `tokenAgent` an agent of the storage.
contract IdentityRegistryStorageTest is TREXSuiteTest {

    /// @dev The storage accepts at most 300 bound identity registries.
    uint256 internal constant MAX_BOUND_REGISTRIES = 300;

    /// @dev The country the tests store or write; the value itself is arbitrary.
    uint16 internal constant NEW_COUNTRY = 250;

    /// @dev Copies of the events of IIdentityRegistryStorage that the tests expect. Solidity 0.8.17 cannot emit an
    ///  event declared in another contract (`emit IIdentityRegistryStorage.Event` needs 0.8.21), so `vm.expectEmit` is
    ///  given these.
    event IdentityStored(address indexed investorAddress, IIdentity indexed identity);
    event IdentityUnstored(address indexed investorAddress, IIdentity indexed identity);
    event IdentityModified(IIdentity indexed oldIdentity, IIdentity indexed newIdentity);
    event CountryModified(address indexed investorAddress, uint16 indexed country);
    event IdentityRegistryBound(address indexed identityRegistry);
    event IdentityRegistryUnbound(address indexed identityRegistry);

    /// @dev Identity registries that are not bound at the start. The storage never calls a bound registry, so these
    ///  are plain addresses.
    address internal registryA = makeAddr("identityRegistryA");
    address internal registryB = makeAddr("identityRegistryB");

    function setUp() public override {
        super.setUp();
        vm.prank(deployer);
        identityRegistryStorage.addAgent(tokenAgent);
    }

    // ----- init -----

    function test_init_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(bytes("Initializable: contract is already initialized"));
        identityRegistryStorage.init();
    }

    // ----- addIdentityToStorage -----

    function test_addIdentityToStorage_StoresTheIdentityAndCountry() public {
        vm.expectEmit(address(identityRegistryStorage));
        emit IdentityStored(charlieWallet, charlieIdentity);
        vm.prank(tokenAgent);
        identityRegistryStorage.addIdentityToStorage(charlieWallet, charlieIdentity, NEW_COUNTRY);

        assertEq(address(identityRegistryStorage.storedIdentity(charlieWallet)), address(charlieIdentity), "identity");
        assertEq(identityRegistryStorage.storedInvestorCountry(charlieWallet), NEW_COUNTRY, "country");
    }

    function test_addIdentityToStorage_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.addIdentityToStorage(charlieWallet, charlieIdentity, NEW_COUNTRY);
    }

    function test_addIdentityToStorage_RevertWhen_IdentityIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.addIdentityToStorage(charlieWallet, IIdentity(address(0)), NEW_COUNTRY);
    }

    function test_addIdentityToStorage_RevertWhen_WalletIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.addIdentityToStorage(address(0), charlieIdentity, NEW_COUNTRY);
    }

    function test_addIdentityToStorage_RevertWhen_WalletIsAlreadyStored() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address stored already"));
        identityRegistryStorage.addIdentityToStorage(bobWallet, charlieIdentity, NEW_COUNTRY);
    }

    // ----- modifyStoredIdentity -----

    function test_modifyStoredIdentity_ReplacesTheStoredIdentity() public {
        vm.expectEmit(address(identityRegistryStorage));
        emit IdentityModified(aliceIdentity, charlieIdentity);
        vm.prank(tokenAgent);
        identityRegistryStorage.modifyStoredIdentity(aliceWallet, charlieIdentity);

        assertEq(address(identityRegistryStorage.storedIdentity(aliceWallet)), address(charlieIdentity), "identity");
    }

    function test_modifyStoredIdentity_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.modifyStoredIdentity(aliceWallet, charlieIdentity);
    }

    function test_modifyStoredIdentity_RevertWhen_IdentityIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.modifyStoredIdentity(aliceWallet, IIdentity(address(0)));
    }

    function test_modifyStoredIdentity_RevertWhen_WalletIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.modifyStoredIdentity(address(0), charlieIdentity);
    }

    function test_modifyStoredIdentity_RevertWhen_WalletIsNotStored() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address not stored yet"));
        identityRegistryStorage.modifyStoredIdentity(charlieWallet, charlieIdentity);
    }

    // ----- modifyStoredInvestorCountry -----

    function test_modifyStoredInvestorCountry_ReplacesTheStoredCountry() public {
        vm.expectEmit(address(identityRegistryStorage));
        emit CountryModified(aliceWallet, NEW_COUNTRY);
        vm.prank(tokenAgent);
        identityRegistryStorage.modifyStoredInvestorCountry(aliceWallet, NEW_COUNTRY);

        assertEq(identityRegistryStorage.storedInvestorCountry(aliceWallet), NEW_COUNTRY, "country");
    }

    function test_modifyStoredInvestorCountry_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.modifyStoredInvestorCountry(aliceWallet, NEW_COUNTRY);
    }

    function test_modifyStoredInvestorCountry_RevertWhen_WalletIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.modifyStoredInvestorCountry(address(0), NEW_COUNTRY);
    }

    function test_modifyStoredInvestorCountry_RevertWhen_WalletIsNotStored() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address not stored yet"));
        identityRegistryStorage.modifyStoredInvestorCountry(charlieWallet, NEW_COUNTRY);
    }

    // ----- removeIdentityFromStorage -----

    function test_removeIdentityFromStorage_DeletesTheIdentityAndCountry() public {
        vm.expectEmit(address(identityRegistryStorage));
        emit IdentityUnstored(aliceWallet, aliceIdentity);
        vm.prank(tokenAgent);
        identityRegistryStorage.removeIdentityFromStorage(aliceWallet);

        assertEq(address(identityRegistryStorage.storedIdentity(aliceWallet)), address(0), "identity");
        assertEq(identityRegistryStorage.storedInvestorCountry(aliceWallet), 0, "country");
    }

    function test_removeIdentityFromStorage_RevertWhen_SenderIsNotAnAgent() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("AgentRole: caller does not have the Agent role"));
        identityRegistryStorage.removeIdentityFromStorage(aliceWallet);
    }

    function test_removeIdentityFromStorage_RevertWhen_WalletIsTheZeroAddress() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.removeIdentityFromStorage(address(0));
    }

    function test_removeIdentityFromStorage_RevertWhen_WalletIsNotStored() public {
        vm.prank(tokenAgent);
        vm.expectRevert(bytes("address not stored yet"));
        identityRegistryStorage.removeIdentityFromStorage(charlieWallet);
    }

    // ----- bindIdentityRegistry -----

    function test_bindIdentityRegistry_BindsTheRegistryAndMakesItAnAgent() public {
        vm.expectEmit(address(identityRegistryStorage));
        emit IdentityRegistryBound(registryA);
        vm.prank(deployer);
        identityRegistryStorage.bindIdentityRegistry(registryA);

        address[] memory linkedRegistries = identityRegistryStorage.linkedIdentityRegistries();
        assertEq(linkedRegistries.length, 2, "two registries should be bound");
        assertEq(linkedRegistries[1], registryA, "registry A should come after the suite's registry");
        assertTrue(identityRegistryStorage.isAgent(registryA), "registry A should be an agent of the storage");
    }

    /// @dev `bindIdentityRegistry` has no owner check of its own: it fails in the `addAgent` call it makes, which is
    ///  reserved to the owner.
    function test_bindIdentityRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistryStorage.bindIdentityRegistry(registryA);
    }

    function test_bindIdentityRegistry_RevertWhen_IdentityRegistryIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.bindIdentityRegistry(address(0));
    }

    function test_bindIdentityRegistry_RevertWhen_ThreeHundredRegistriesAreAlreadyBound() public {
        // The suite's identity registry is already bound: bind 299 more to reach the limit.
        vm.startPrank(deployer);
        for (uint256 i = 1; i < MAX_BOUND_REGISTRIES; ++i) {
            identityRegistryStorage.bindIdentityRegistry(makeAddr(string.concat("identityRegistry", vm.toString(i))));
        }
        assertEq(identityRegistryStorage.linkedIdentityRegistries().length, MAX_BOUND_REGISTRIES, "storage is full");

        vm.expectRevert(bytes("cannot bind more than 300 IR to 1 IRS"));
        identityRegistryStorage.bindIdentityRegistry(registryA);
        vm.stopPrank();
    }

    // ----- unbindIdentityRegistry -----

    /// @dev The storage fills the gap with the last registry, so the order of the others can change.
    function test_unbindIdentityRegistry_UnbindsTheIdentityRegistry() public {
        vm.startPrank(deployer);
        identityRegistryStorage.bindIdentityRegistry(registryA);
        identityRegistryStorage.bindIdentityRegistry(registryB);

        vm.expectEmit(address(identityRegistryStorage));
        emit IdentityRegistryUnbound(registryA);
        identityRegistryStorage.unbindIdentityRegistry(registryA);
        vm.stopPrank();

        address[] memory linkedRegistries = identityRegistryStorage.linkedIdentityRegistries();
        assertEq(linkedRegistries.length, 2, "two registries should remain bound");
        assertEq(linkedRegistries[0], address(identityRegistry), "first registry");
        assertEq(linkedRegistries[1], registryB, "the last registry should take the unbound slot");
        assertFalse(identityRegistryStorage.isAgent(registryA), "registry A should no longer be an agent");
    }

    function test_unbindIdentityRegistry_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        identityRegistryStorage.unbindIdentityRegistry(address(identityRegistry));
    }

    function test_unbindIdentityRegistry_RevertWhen_IdentityRegistryIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        identityRegistryStorage.unbindIdentityRegistry(address(0));
    }

    function test_unbindIdentityRegistry_RevertWhen_IdentityRegistryIsNotBound() public {
        vm.startPrank(deployer);
        identityRegistryStorage.unbindIdentityRegistry(address(identityRegistry));

        vm.expectRevert(bytes("identity registry is not stored"));
        identityRegistryStorage.unbindIdentityRegistry(address(identityRegistry));
        vm.stopPrank();
    }

}
