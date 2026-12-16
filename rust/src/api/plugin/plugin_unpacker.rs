use crate::api::plugin::manifest::{Manifest, CURRENT_MANIFEST_VERSION};
use crate::api::plugin::registrar::get_plugin_type_from_string;
use crate::api::plugin::types::{PluginInstallResult, PluginInstallStatus};
use anyhow::{Context, Result};
use std::cmp::Ordering;
use std::fs::{self, File};
use std::io::{BufReader, Write};
use zip::ZipArchive;

fn parse_version_int(version: &str) -> Option<u64> {
    let trimmed = version.trim();
    if trimmed.is_empty() || !trimmed.chars().all(|c| c.is_ascii_digit()) {
        return None;
    }
    trimmed.parse::<u64>().ok()
}

pub async fn unpack_and_read_manifest(
    archive_path: &str,
    temp_dir: &str,
) -> Result<(Manifest, String)> {
    let now_nanos = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .context("System clock before UNIX_EPOCH")?
        .as_nanos();

    let temp_plugin_dir = format!(
        "{}/plugin_temp_{}",
        temp_dir,
        now_nanos
    );

    unpack_plugin(archive_path, &temp_plugin_dir, Some("sspl")).await?;

    // SSPL has an internal ShineStream marker; renaming another archive is not conversion.
    let marker_path = std::path::Path::new(&temp_plugin_dir).join("sspl.json");
    let marker_content = match tokio::fs::read_to_string(&marker_path).await {
        Ok(content) => content,
        Err(_) => {
            let _ = tokio::fs::remove_dir_all(&temp_plugin_dir).await;
            anyhow::bail!("Invalid .sspl package: missing root sspl.json marker");
        }
    };
    let marker: serde_json::Value = match serde_json::from_str(&marker_content) {
        Ok(marker) => marker,
        Err(_) => {
            let _ = tokio::fs::remove_dir_all(&temp_plugin_dir).await;
            anyhow::bail!("Invalid .sspl package marker JSON");
        }
    };
    if marker.get("format").and_then(|value| value.as_str()) != Some("shinestream-plugin")
        || marker.get("format_version").and_then(|value| value.as_u64()) != Some(1)
    {
        let _ = tokio::fs::remove_dir_all(&temp_plugin_dir).await;
        anyhow::bail!("Unsupported package format: expected ShineStream SSPL version 1");
    }

    let manifest_path = format!("{}/manifest.json", temp_plugin_dir);
    let manifest = match Manifest::from_file(&manifest_path).await {
        Ok(manifest) => manifest,
        Err(error) => {
            let _ = tokio::fs::remove_dir_all(&temp_plugin_dir).await;
            return Err(error).with_context(|| format!("Failed to load manifest from {}", manifest_path));
        }
    };
    for required_file in ["plugin.js", "plugin.wasm", "plugin.wit"] {
        let required_path = std::path::Path::new(&temp_plugin_dir).join(required_file);
        if !required_path.is_file() {
            let _ = tokio::fs::remove_dir_all(&temp_plugin_dir).await;
            anyhow::bail!("Invalid .sspl package: missing {}", required_file);
        }
    }

    Ok((manifest, temp_plugin_dir))
}

pub async fn install_plugin(
    temp_plugin_dir: &str,
    manifest: &Manifest,
    plugins_dir: &str,
) -> Result<(String, PluginInstallStatus)> {
    let plugin_install_dir = format!("{}/{}", plugins_dir, manifest.id);
    let path = std::path::Path::new(&plugin_install_dir);

    let mut status = PluginInstallStatus::Installed;

    if path.exists() {
        // Check existing plugin version for comparison
        let existing_manifest_path = path.join("manifest.json");
        if existing_manifest_path.exists() {
            let existing_manifest_path_string =
                existing_manifest_path.to_string_lossy().to_string();
            if let Ok(existing_manifest) = Manifest::from_file(&existing_manifest_path_string).await
            {
                if let (Some(new_ver), Some(old_ver)) = (
                    parse_version_int(&manifest.version),
                    parse_version_int(&existing_manifest.version),
                ) {
                    match new_ver.cmp(&old_ver) {
                        Ordering::Greater => {
                            status = PluginInstallStatus::Updated;
                        }
                        Ordering::Equal => {
                            status = PluginInstallStatus::AlreadyInstalled;
                        }
                        Ordering::Less => {
                            status = PluginInstallStatus::Downgraded;
                        }
                    }
                }
            }
        }

        // Remove existing
        tokio::fs::remove_dir_all(&plugin_install_dir)
            .await
            .with_context(|| {
                format!(
                    "Failed to remove existing plugin at '{}'",
                    plugin_install_dir
                )
            })?;
    }

    tokio::fs::create_dir_all(&plugin_install_dir)
        .await
        .with_context(|| format!("Failed to create directory '{}'", plugin_install_dir))?;

    copy_plugin_tree(temp_plugin_dir, &plugin_install_dir).await?;

    Ok((manifest.id.clone(), status))
}

pub async fn install_packed_plugin(
    packed_file_path: &str,
    plugins_dir: &str,
    temp_dir: &str,
    should_load: bool,
    policy_country_code: &str,
    manager: Option<&crate::api::plugin::plugin::PluginManager>,
) -> Result<PluginInstallResult> {
    let (manifest, temp_plugin_dir) = unpack_and_read_manifest(packed_file_path, temp_dir).await?;

    let cleanup = || async {
        let _ = tokio::fs::remove_dir_all(&temp_plugin_dir).await;
    };

    if manifest.manifest_version != CURRENT_MANIFEST_VERSION {
        cleanup().await;
        return Ok(PluginInstallResult {
            status: PluginInstallStatus::Failed,
            plugin_id: manifest.id,
            error: Some(format!(
                "Manifest version mismatch: Expected {}, got {}",
                CURRENT_MANIFEST_VERSION, manifest.manifest_version
            )),
        });
    }

    if !manifest.country_allowlist.is_empty() {
        let normalized = policy_country_code.to_uppercase();
        if normalized.is_empty() || !manifest.country_allowlist.contains(&normalized) {
            cleanup().await;
            return Ok(PluginInstallResult {
                status: PluginInstallStatus::Failed,
                plugin_id: manifest.id,
                error: Some(format!(
                    "country restriction: requires {}, got '{}'",
                    manifest.country_allowlist.join(","),
                    if normalized.is_empty() { "<unset>" } else { &normalized }
                )),
            });
        }
    }

    if let Some(plugin_mgr) = manager {
        if let Some(plugin_type) = get_plugin_type_from_string(manifest.plugin_type()) {
            if plugin_mgr.is_plugin_loaded(&manifest.id, plugin_type).await {
                cleanup().await;
                return Ok(PluginInstallResult {
                    status: PluginInstallStatus::PluginLoaded,
                    plugin_id: manifest.id,
                    error: Some("Plugin is currently loaded".to_string()),
                });
            }
        }
    }

    let install_res = install_plugin(&temp_plugin_dir, &manifest, plugins_dir).await;
    cleanup().await;

    let (plugin_id, status) = install_res?;

    if should_load {
        if let Some(plugin_mgr) = manager {
            let plugin_type = get_plugin_type_from_string(manifest.plugin_type())
                .ok_or_else(|| anyhow::anyhow!("Unknown type: {}", manifest.plugin_type()))?;

            let plugin_path = format!("{}/{}/plugin.wasm", plugins_dir, plugin_id);

            plugin_mgr
                .load_plugin_from_path(&plugin_id, plugin_type, &plugin_path)
                .await
                .map_err(|e| anyhow::anyhow!("Failed to load: {}", e))?;
        }
    }

    Ok(PluginInstallResult {
        status,
        plugin_id,
        error: None,
    })
}

pub async fn unpack_plugin(
    archive_path: &str,
    output_folder: &str,
    expected_extension: Option<&str>,
) -> Result<()> {
    if archive_path.is_empty() || output_folder.is_empty() {
        anyhow::bail!("Archive path and output folder cannot be empty");
    }

    let path = std::path::Path::new(archive_path);
    if !path.exists() {
        anyhow::bail!("Archive file not found: {}", archive_path);
    }

    if let Some(expected_ext) = expected_extension {
        match path.extension() {
            Some(ext) if ext == expected_ext => {}
            Some(ext) => anyhow::bail!(
                "Expected .{} extension, got .{}",
                expected_ext,
                ext.to_string_lossy()
            ),
            None => anyhow::bail!("Expected .{} extension, got none", expected_ext),
        }
    }

    tokio::fs::create_dir_all(output_folder)
        .await
        .with_context(|| format!("Failed to create directory '{}'", output_folder))?;

    let archive_path_owned = archive_path.to_string();
    let output_folder_owned = output_folder.to_string();
    tokio::task::spawn_blocking(move || -> Result<()> {
        let file = File::open(&archive_path_owned)
            .with_context(|| format!("Failed to open '{}'", archive_path_owned))?;
        let mut archive = ZipArchive::new(BufReader::new(file))
            .with_context(|| "Invalid .sspl ZIP archive")?;
        if archive.len() > 1024 {
            anyhow::bail!("Plugin package contains too many entries (maximum 1024)");
        }

        let root = std::path::Path::new(&output_folder_owned);
        fs::create_dir_all(root)?;
        let mut total_uncompressed: u64 = 0;

        for index in 0..archive.len() {
            let mut entry = archive.by_index(index)
                .with_context(|| format!("Could not read ZIP entry {}", index))?;
            let relative = entry.enclosed_name()
                .ok_or_else(|| anyhow::anyhow!("Unsafe path in plugin archive"))?
                .to_path_buf();

            if entry.unix_mode().map(|mode| (mode & 0o170000) == 0o120000).unwrap_or(false) {
                anyhow::bail!("Symbolic links are not allowed in .sspl packages");
            }

            total_uncompressed = total_uncompressed.saturating_add(entry.size());
            if total_uncompressed > 128 * 1024 * 1024 {
                anyhow::bail!("Plugin package exceeds the 128 MiB unpacked size limit");
            }

            let destination = root.join(relative);
            if entry.is_dir() {
                fs::create_dir_all(&destination)?;
                continue;
            }
            if let Some(parent) = destination.parent() {
                fs::create_dir_all(parent)?;
            }
            let mut output = File::create(&destination)?;
            std::io::copy(&mut entry, &mut output)
                .with_context(|| format!("Could not extract '{}'", destination.display()))?;
            output.flush()?;
        }
        Ok(())
    })
    .await??;

    Ok(())
}

async fn copy_plugin_tree(source: &str, destination: &str) -> Result<()> {
    let source = source.to_string();
    let destination = destination.to_string();
    tokio::task::spawn_blocking(move || -> Result<()> {
        fn copy_dir(from: &std::path::Path, to: &std::path::Path) -> Result<()> {
            fs::create_dir_all(to)?;
            for entry in fs::read_dir(from)? {
                let entry = entry?;
                let path = entry.path();
                let target = to.join(entry.file_name());
                let metadata = fs::symlink_metadata(&path)?;
                if metadata.file_type().is_symlink() {
                    anyhow::bail!("Symlinks are not allowed in installed plugins");
                } else if metadata.is_dir() {
                    copy_dir(&path, &target)?;
                } else if metadata.is_file() {
                    fs::copy(&path, &target)?;
                }
            }
            Ok(())
        }
        copy_dir(std::path::Path::new(&source), std::path::Path::new(&destination))
    }).await??;
    Ok(())
}

pub fn scan_sspl_files(directory: &str) -> Result<Vec<String>> {
    let mut files = Vec::new();
    let paths = std::fs::read_dir(directory)
        .with_context(|| format!("Failed to read directory '{}'", directory))?;

    for path in paths {
        let path = path.with_context(|| "Failed to read entry")?.path();
        if path.extension().and_then(|s| s.to_str()) == Some("sspl") {
            if let Some(path_str) = path.to_str() {
                files.push(path_str.to_string());
            }
        }
    }
    Ok(files)
}
