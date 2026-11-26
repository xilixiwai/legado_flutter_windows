# 2026-11-26 历史资料重新归并与恢复索引

本次审查 `E:/AI/AiCoding/legado_windows_archive`，将仍有独立价值的参考源码、原始证据和历史数据差异重新归并到当前开发树 `E:/AI/AiCoding/legado_windows/build/codex-liquid-study`。下列相对路径均以该开发树为根。这是本地长期保留资料，虽然位于 ignored 的 `build/`，也不能按可再生产物清理；两个包均未上传 Git 远端，普通源码提交或 Git bundle 不包含它们。旧归档目录已按校验后的清单清理，最终数量、保护校验和空间结果见 `docs/WORK_LOG.md` 本轮交付记录及本地 `build/task-tmp/archive-review-20261126/` 审计摘要。

## 保留包与校验值

| 路径 | 字节数 | SHA256 |
| --- | ---: | --- |
| `build/retained-archive/2026-11-13/reference-sources.tar.xz` | 25,076,080 | `bc9a3d1040dfc5276e949db048c7df88f849e1ad99d37b64f529e62b2862a159` |
| `build/retained-archive/2026-11-13/history-evidence.tar.xz` | 11,136,604 | `314536f55e4925a15749fdbcd3fa54dd01dc8ebb562a3fddc0222279e17026ec` |

两个包均已逐成员读回并核验 SHA256。参考包保留 138 个原文件；历史证据包将 3,077 个原路径映射到 2,029 个去重对象，并保留治理记录与本次审查记录，共核验 2,195 个成员。历史文档中的原始 ZIP 哈希、固定提交和源码指纹继续表示原证据，不应换成上述重新封装后的包哈希。

## 资料范围与边界

- 参考包保留 `legado-jingshiro@ae1c1622a9c7986f1877cb95725de2ed3a345f65` 和 `legado-with-MD3@f5c45b7f7101e339b7740b50d11eb62577523c19` 的两份浅克隆 Git 存储，已检查对象与固定提交的源码导出能力；它们能恢复所记固定提交，不代表完整上游历史，也不改变本项目独立维护的方针。
- 两份 KOReader Git 存储是 partial/promisor 元数据，不能作为完整源码的离线备份。参考包另保留 20 份选定研究源码和许可证；未保留的外部源码不能由这些元数据保证恢复。原研究报告的来源 URL、版本和文件哈希仍用于判断具体材料的身份。
- 历史证据包保留以下五个原始证据 ZIP，以及独有脚本、原始日志、报告、关键界面证据和小型合成失败夹具。ZIP 字节未改写；恢复后应继续按对应报告目录的原始清单校验。
- `governance-records/` 保留原治理包的 150 个成员，`review/` 保留本次逐路径清单、处置映射和审查脚本。它们用于追溯原位置、覆盖关系及保留理由，不要求重新建立整套历史工作区。
- `review/database-history-delta.json` 离线保留三条有独立价值的历史用户记录：旧私有库独有的一条书源、一条 Cookie，以及另一旧库中与当前同 ID 但内容不同的一条阅读会话。该文件含原始用户数据，只供本地审查，不自动导入当前数据库。审查记录为同目录 `database-history-delta-audit.json`。
- 已保留旧 v9 单书正文缓存回滚所需的 TXT、元数据、封面、关联行及操作/恢复记录，通过原路径索引定位。它是历史回滚证据，恢复时不得覆盖当前数据库、阅读进度或活动缓存。外部仍存在且字节一致的原始书籍无需重复收进本包。

五个原 ZIP 的索引键均以 `2026-11-13/history/build/` 开头：

| 该前缀下的原路径 | 原字节数 |
| --- | ---: |
| `quality-audit-20261108/quality-audit-evidence.zip` | 168,183 |
| `epub-search-audit-20261108/epub-search-audit-evidence.zip` | 196,387 |
| `epub-phase1-20261108/epub-phase1-evidence.zip` | 341,827 |
| `epub-phase1-20261108/supplement/epub-large-supplement-evidence.zip` | 59,131 |
| `reader-phase2-20261108/reader-phase2-evidence.zip` | 2,147,911 |

## 按单文件恢复

只恢复本次需要的成员到新建的独立任务目录，先验证包，再验证成员，最后写出文件。不要整包回灌历史工作区，也不要把恢复目标设为真实数据库、当前缓存、正式运行目录或原始归档目录。恢复前仍须执行项目空间门禁，预留所选文件及后续解压所需空间。

1. 在当前开发树核对包大小和本页完整 SHA256；不一致时停止，不使用其中的索引。
2. 读取包内 `MANIFEST.json`。历史证据包的 `sourcePaths` 是“原归档相对路径 → SHA256”，实体为 `objects/<SHA256>`，原长度在 `objectBytes[SHA256]`。参考包的清单是“原归档相对路径 → {bytes, sha256}”，实体直接使用该原路径。
3. 精确选择一个原路径，读取对应普通文件成员，核对长度和 SHA256。不得调用整包 `extractall`，也不把成员名直接拼接为输出路径。
4. 校验通过后，在尚不存在的任务目录中以排他创建方式写出所选文件，保留包、原路径、成员名和校验值。恢复原 ZIP 后，再依对应报告的原清单验包和解压；原文档中的复测命令路径需指向这个独立任务目录。

以下 Python 标准库示例仅恢复 quality audit 的原 ZIP；从 `E:/AI/AiCoding/legado_windows/build/codex-liquid-study` 执行。目录已存在时会停止，应为另一项恢复工作选新目录名。

```python
import hashlib
import json
import tarfile
from pathlib import Path

archive = Path("build/retained-archive/2026-11-13/history-evidence.tar.xz")
archive_sha = "314536f55e4925a15749fdbcd3fa54dd01dc8ebb562a3fddc0222279e17026ec"
if archive.stat().st_size != 11136604:
    raise ValueError("archive size mismatch")
if hashlib.sha256(archive.read_bytes()).hexdigest() != archive_sha:
    raise ValueError("archive SHA256 mismatch")

original = "2026-11-13/history/build/quality-audit-20261108/quality-audit-evidence.zip"
with tarfile.open(archive, "r:xz") as package:
    manifest = json.load(package.extractfile("MANIFEST.json"))
    expected_sha = manifest["sourcePaths"][original]
    expected_size = manifest["objectBytes"][expected_sha]
    member_name = "objects/" + expected_sha
    member = package.getmember(member_name)
    if not member.isfile() or member.size != expected_size:
        raise ValueError("member type or size mismatch")
    content = package.extractfile(member).read()
if len(content) != expected_size:
    raise ValueError("content size mismatch")
if hashlib.sha256(content).hexdigest() != expected_sha:
    raise ValueError("member SHA256 mismatch")

destination = Path("build/task-tmp/archive-restore-20261126-quality-example")
destination.mkdir(parents=True, exist_ok=False)
output = destination / "quality-audit-evidence.zip"
with output.open("xb") as restored:
    restored.write(content)
print(original, member_name, len(content), expected_sha, output)
```

恢复参考文件时，换用参考包及其大小/SHA256，以 `metadata = manifest[original]` 取得预期 `bytes`、`sha256`，并令 `member_name = original`，其余单文件校验与独立输出步骤相同。`review/` 和 `governance-records/` 是历史证据包中的直接成员，不经 `sourcePaths`；应先核验整个包，再按明确成员名读取和记录恢复文件的摘要。需要恢复历史差异文件时，可使用下列已登记的成员校验值，仍只写到独立任务目录：

| 直接成员 | 字节数 | SHA256 |
| --- | ---: | --- |
| `review/database-history-delta.json` | 22,645 | `2d1d0af4a993fbc2ab1adcf14d4f240ca9ecd9ff5e530b06317385b6a772b5b2` |
| `review/database-history-delta-audit.json` | 2,465 | `1c978ce898223dffb125ae55f4f7505480bb593511d45daa648cdeaed9b5818a` |

恢复完成不等于将历史数据合并到当前运行状态。历史数据库差异、Cookie 和旧缓存只保留为离线材料；如后续确有恢复需求，需先核对当前记录与目标范围，再单独实施。
