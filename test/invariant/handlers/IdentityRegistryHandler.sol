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

import { Test } from "@forge-std/Test.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";

/// @title IdentityRegistryHandler
/// @notice The actions the identity registry invariant suite performs in random order: registering, updating and
///  deleting wallets, through either of two registries that share one storage.
/// @dev Forge calls the external functions of this contract in random sequences. Each one picks a registry, a wallet
///  and an identity from fixed pools with its random seeds, calls the registry as its agent, and swallows the revert
///  if the registry refuses. On success it updates a "ghost" copy of what the shared storage should hold.
contract IdentityRegistryHandler is Test {

    /// @dev Agent of both registries.
    address public immutable agent;

    /// @dev The registries, wallets and identities the handler picks from.
    IdentityRegistry[] internal registries;
    address[] internal wallets;
    IIdentity[] internal identities;

    /// @dev Wallet => the identity the shared storage should hold for it (zero when unregistered).
    mapping(address => IIdentity) public ghostIdentity;
    /// @dev Wallet => the country the shared storage should hold for it (zero when unregistered).
    mapping(address => uint16) public ghostCountry;

    // Call counters, for the call summary.
    uint256 public callsRegister;
    uint256 public callsUpdateIdentity;
    uint256 public callsUpdateCountry;
    uint256 public callsDelete;
    uint256 public successfulWrites;

    constructor(
        address _agent,
        IdentityRegistry[] memory _registries,
        address[] memory _wallets,
        IIdentity[] memory _identities
    ) {
        agent = _agent;
        registries = _registries;
        wallets = _wallets;
        identities = _identities;
        for (uint256 i = 0; i < _wallets.length; ++i) {
            ghostIdentity[_wallets[i]] = _registries[0].identity(_wallets[i]);
            ghostCountry[_wallets[i]] = _registries[0].investorCountry(_wallets[i]);
        }
    }

    /// @dev Registers the picked wallet with the picked identity and `_country`, through the picked registry.
    function registerIdentity(uint256 _registrySeed, uint256 _walletSeed, uint256 _identitySeed, uint16 _country)
        external
    {
        ++callsRegister;
        IdentityRegistry registry = _pickRegistry(_registrySeed);
        address wallet = _pickWallet(_walletSeed);
        IIdentity identity = _pickIdentity(_identitySeed);

        vm.prank(agent);
        try registry.registerIdentity(wallet, identity, _country) {
            ++successfulWrites;
            ghostIdentity[wallet] = identity;
            ghostCountry[wallet] = _country;
        } catch { }
    }

    /// @dev Gives the picked wallet the picked identity, through the picked registry.
    function updateIdentity(uint256 _registrySeed, uint256 _walletSeed, uint256 _identitySeed) external {
        ++callsUpdateIdentity;
        IdentityRegistry registry = _pickRegistry(_registrySeed);
        address wallet = _pickWallet(_walletSeed);
        IIdentity identity = _pickIdentity(_identitySeed);

        vm.prank(agent);
        try registry.updateIdentity(wallet, identity) {
            ++successfulWrites;
            ghostIdentity[wallet] = identity;
        } catch { }
    }

    /// @dev Gives the picked wallet `_country`, through the picked registry.
    function updateCountry(uint256 _registrySeed, uint256 _walletSeed, uint16 _country) external {
        ++callsUpdateCountry;
        IdentityRegistry registry = _pickRegistry(_registrySeed);
        address wallet = _pickWallet(_walletSeed);

        vm.prank(agent);
        try registry.updateCountry(wallet, _country) {
            ++successfulWrites;
            ghostCountry[wallet] = _country;
        } catch { }
    }

    /// @dev Unregisters the picked wallet, through the picked registry.
    function deleteIdentity(uint256 _registrySeed, uint256 _walletSeed) external {
        ++callsDelete;
        IdentityRegistry registry = _pickRegistry(_registrySeed);
        address wallet = _pickWallet(_walletSeed);

        vm.prank(agent);
        try registry.deleteIdentity(wallet) {
            ++successfulWrites;
            delete ghostIdentity[wallet];
            delete ghostCountry[wallet];
        } catch { }
    }

    // ----- Views used by the invariant contract -----

    /// @notice The number of wallets in the pool.
    function walletCount() external view returns (uint256) {
        return wallets.length;
    }

    /// @notice The pool wallet at `_index`.
    function walletAt(uint256 _index) external view returns (address) {
        return wallets[_index];
    }

    /// @notice The number of registries.
    function registryCount() external view returns (uint256) {
        return registries.length;
    }

    /// @notice The registry at `_index`.
    function registryAt(uint256 _index) external view returns (IdentityRegistry) {
        return registries[_index];
    }

    // ----- Internals -----

    /// @dev The registry that a random `_seed` picks.
    function _pickRegistry(uint256 _seed) private view returns (IdentityRegistry) {
        return registries[_seed % registries.length];
    }

    /// @dev The pool wallet that a random `_seed` picks.
    function _pickWallet(uint256 _seed) private view returns (address) {
        return wallets[_seed % wallets.length];
    }

    /// @dev The pool identity that a random `_seed` picks.
    function _pickIdentity(uint256 _seed) private view returns (IIdentity) {
        return identities[_seed % identities.length];
    }

}
