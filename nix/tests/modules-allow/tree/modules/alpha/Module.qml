// A module that needs another, in single quotes (the flake check
// modules-allow)
import qs.registry

ModuleSpec {
    name: "alpha"
    needs: ['probe']
}
