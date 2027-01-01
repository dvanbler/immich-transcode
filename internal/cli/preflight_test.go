package cli

import (
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// A server too old for the search filter is refused up front, by name.
func TestOldServerRefused(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/api/server/version" {
			t.Errorf("request to %s after the version check", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"major":3,"minor":1,"patch":0}`))
	}))
	defer srv.Close()
	dir := t.TempDir()
	bin := filepath.Join(dir, "immich-transcode")
	if out, err := exec.Command("go", "build", "-o", bin, "../..").CombinedOutput(); err != nil {
		t.Fatalf("build: %v %s", err, out)
	}
	cfg := filepath.Join(dir, "config.yaml")
	if err := os.WriteFile(cfg, []byte("server_url: "+srv.URL+"\nbackup_dir: "+filepath.Join(dir, "backup")+"\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	cmd := exec.Command(bin, "--config", cfg, "scan")
	cmd.Env = append(os.Environ(), "IMMICH_API_KEY=key")
	out, err := cmd.CombinedOutput()
	if err == nil || !strings.Contains(string(out), "Immich server is v3.1.0; immich-transcode requires v3.2.0 or later") {
		t.Errorf("scan: err %v, output:\n%s", err, out)
	}
}
