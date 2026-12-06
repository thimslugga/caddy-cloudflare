// Package curves registers hybrid post-quantum key exchange names with Caddy.
//
// Go's crypto/tls supports SecP256r1MLKEM768 and SecP384r1MLKEM1024, but
// Caddy does not accept them in the Caddyfile "curves" option. This package
// adds the names until upstream does so (caddyserver/caddy#8497). Delete this
// package and its xcaddy "--with" flag once a Caddy release includes it.
package curves

import (
	"crypto/tls"

	"github.com/caddyserver/caddy/v2/modules/caddytls"
)

func init() {
	caddytls.SupportedCurves["secp256r1mlkem768"] = tls.SecP256r1MLKEM768
	caddytls.SupportedCurves["secp384r1mlkem1024"] = tls.SecP384r1MLKEM1024
}
