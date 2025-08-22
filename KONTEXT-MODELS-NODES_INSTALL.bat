@echo off
setlocal enabledelayedexpansion

rem ----------------------------------------------------------------
rem  Kontext  ▸  download missing models + clone / update nodes
rem  Put this file in …\ComfyUI\  (next to models\ and custom_nodes\)
rem ----------------------------------------------------------------

:: ── 1. CHOOSE QUANTIZATION ─────────────────────────────────────
:CHOOSE_MODEL
echo(
echo Which Kontext quantization do you need?
echo 1) Q4_K_S   – GPUs under 12 GB
echo 2) Q5_K_S   – GPUs 12-16 GB
echo 3) Q8_0     – Best quality, GPUs 16 GB+
set /p "MODEL_CHOICE=Enter 1, 2 or 3: "
if "!MODEL_CHOICE!"=="1" (set "MODEL_VERSION=Q4_K_S") ^
else if "!MODEL_CHOICE!"=="2" (set "MODEL_VERSION=Q5_K_S") ^
else if "!MODEL_CHOICE!"=="3" (set "MODEL_VERSION=Q8_0") ^
else (echo Invalid;&timeout /t 2 >nul&goto CHOOSE_MODEL)

:: ── 2. OPTIONAL FP8 DIFFUSION ──────────────────────────────────
echo(
set /p "FP8_CHOICE=Also download the FP8 e4m3fn diffusion model? (y/n): "
if /I "!FP8_CHOICE!"=="y" (set "DOWNLOAD_FP8=true") else (set "DOWNLOAD_FP8=false")

:: ── 3. OPTIONAL NUNCHAKU ───────────────────────────────────────
echo(
echo Install Nunchaku (super-ultra-fast pipeline)?
echo 1) YES – NVIDIA 5000-series GPUs  (fp4)
echo 2) YES – Older GPUs              (int4)
echo 3) NO
set /p "NUNCHAKU_CHOICE=Enter 1, 2 or 3: "
if "!NUNCHAKU_CHOICE!"=="1" (
    set "INSTALL_NUNCHAKU=true"
    set "NUNCHAKU_MODEL=svdq-fp4_r32-flux.1-kontext-dev.safetensors"
) else if "!NUNCHAKU_CHOICE!"=="2" (
    set "INSTALL_NUNCHAKU=true"
    set "NUNCHAKU_MODEL=svdq-int4_r32-flux.1-kontext-dev.safetensors"
) else (
    set "INSTALL_NUNCHAKU=false"
)

:: ── 4. CONSTANTS ───────────────────────────────────────────────
set "HF=https://huggingface.co/Aitrepreneur/FLX/resolve/main"
set "COMFY=%CD%"
set "PY=%COMFY%\..\python_embeded\python.exe"

:: ── 5. NEED GIT ────────────────────────────────────────────────
git --version >nul 2>&1 || (
    echo [ERROR] Git is not in PATH – install Git and try again.
    pause & exit /b 1
)

:: ── 6. CLONE / UPDATE CORE NODES ───────────────────────────────
echo(
echo -------- Checking custom nodes --------
pushd custom_nodes

call :get_node "ComfyUI-Manager"          "https://github.com/ltdrdata/ComfyUI-Manager.git"
call :get_node "ComfyUI-GGUF"             "https://github.com/city96/ComfyUI-GGUF.git"
call :get_node "rgthree-comfy"            "https://github.com/rgthree/rgthree-comfy.git"
call :get_node "ComfyUI-KJNodes"          "https://github.com/kijai/ComfyUI-KJNodes.git"
call :get_node "ComfyUI-Crystools"        "https://github.com/crystian/ComfyUI-Crystools.git"
call :get_node "ComfyUI_essentials"       "https://github.com/cubiq/ComfyUI_essentials.git"
call :get_node "wlsh_nodes"               "https://github.com/wallish77/wlsh_nodes.git"
call :get_node "ComfyUI-NAG"              "https://github.com/ChenDarYen/ComfyUI-NAG.git"

popd

:: ── 7. INSTALL NUNCHAKU IF CHOSEN ──────────────────────────────
if "!INSTALL_NUNCHAKU!"=="true" (
    echo(
    echo -------- Installing Nunchaku --------

    pushd ..\python_embeded

    echo • Uninstalling conflicting packages…
    "%PY%" -m pip uninstall nunchaku insightface facexlib filterpy diffusers accelerate onnxruntime -y

    echo • Installing dev wheel…
    "%PY%" -m pip install https://github.com/mit-han-lab/nunchaku/releases/download/v0.3.1dev20250609/nunchaku-0.3.1.dev20250609+torch2.7-cp312-cp312-win_amd64.whl

    echo • facexlib, cython, insightface, onnxruntime…
    "%PY%" -m pip install facexlib
    "%PY%" -m pip install cython

    curl -L -o insightface-0.7.3-cp312-cp312-win_amd64.whl "%HF%/insightface-0.7.3-cp312-cp312-win_amd64.whl?download=true" --ssl-no-revoke
    "%PY%" -m pip install insightface-0.7.3-cp312-cp312-win_amd64.whl
    del insightface-0.7.3-cp312-cp312-win_amd64.whl

    "%PY%" -m pip install onnxruntime
    "%PY%" -m pip install onnxruntime-gpu

    popd

    echo • Cloning / updating ComfyUI-nunchaku node…
    pushd custom_nodes
    call :get_node "ComfyUI-nunchaku" "https://github.com/mit-han-lab/ComfyUI-nunchaku.git"
    popd
)

:: ── 8. DOWNLOAD MODELS IF MISSING ─────────────────────────────
echo(
echo -------- Checking Kontext model files --------
pushd models

:: LoRA
call :grab loras\FLUX.1-Turbo-Alpha.safetensors ^
     "%HF%/FLUX.1-Turbo-Alpha.safetensors?download=true"

:: --- CLIP ---
call :grab clip\clip_l.safetensors ^
     "%HF%/clip_l.safetensors?download=true"
	 
:: Text encoder
call :grab text_encoders\t5xxl_fp8_e4m3fn_scaled.safetensors ^
     "%HF%/t5xxl_fp8_e4m3fn_scaled.safetensors?download=true"

:: UNet – user-chosen quantization
call :grab unet\flux1-kontext-dev-%MODEL_VERSION%.gguf ^
     "%HF%/flux1-kontext-dev-%MODEL_VERSION%.gguf?download=true"

:: Optional FP8 diffusion
if "!DOWNLOAD_FP8!"=="true" (
    call :grab diffusion_models\flux1-kontext-dev-fp8-e4m3fn.safetensors ^
         "%HF%/flux1-kontext-dev-fp8-e4m3fn.safetensors?download=true"
)

:: Upscalers
for %%F in (4x-ClearRealityV1.pth RealESRGAN_x4plus_anime_6B.pth) do (
    call :grab upscale_models\%%F "%HF%/%%F"
)

:: VAE
call :grab vae\ae.safetensors ^
     "%HF%/ae.safetensors?download=true"

:: Nunchaku diffusion (if chosen)
if "!INSTALL_NUNCHAKU!"=="true" (
    call :grab diffusion_models\!NUNCHAKU_MODEL! ^
         "%HF%/!NUNCHAKU_MODEL!?download=true"
)

popd

:: ── 9. DONE ────────────────────────────────────────────────────
echo(
echo -------------------------------------------------------------
echo   All Kontext models and nodes are now up-to-date
echo -------------------------------------------------------------
pause
exit /b



:: ==============================================================

::  SUBROUTINE ▸ get_node
::  Clone when absent, otherwise pull; always (re)install requirements
:get_node
rem  %1 = local folder   %2 = repo URL   [%3 = optional clone flags]
set "DIR=%~1"
set "URL=%~2"
set "FLAGS=%~3"

if not exist "%DIR%" (
    echo   • cloning %DIR%
    git clone %FLAGS% "%URL%" "%DIR%"
) else (
    echo   • updating %DIR%
    if exist "%DIR%\.git" (
        git -C "%DIR%" pull --ff-only --recurse-submodules
        git -C "%DIR%" submodule update --init --recursive
    ) else (
        echo     [WARN] %DIR% exists but is not a git repo – skipping update.
    )
)

if exist "%DIR%\requirements.txt" (
    echo     – installing / upgrading Python deps for %DIR%
    "%PY%" -m pip install --upgrade -r "%DIR%\requirements.txt"
)
goto :eof



::  SUBROUTINE ▸ grab
::  Download file only if missing
:grab
rem  %1 = relative save path   %2 = full URL
if not exist "%~dp1" mkdir "%~dp1"
if not exist "%~1" (
    echo   • downloading %~nx1
    curl -L -o "%~1" "%~2" --ssl-no-revoke
    if errorlevel 1 echo     [!] Failed: %~nx1
) else (
    echo   • %~nx1 already present – skipping
)
goto :eof
