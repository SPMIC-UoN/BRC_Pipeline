#!/bin/bash
# Last update: 26/11/2026

# Authors: Stefan Pszczolkowski, Ali-Reza Mohammadi-Nejad, & Stamatios N Sotiropoulos
#
# Copyright 2018 University of Nottingham
#
set -e

source $BRC_GLOBAL_SCR/log.shlib  # Logging related functions

# function for parsing options
getopt1()
{
    local sopt="$1"
    shift 1
    local fn
    for fn in "$@" ; do
        case "$fn" in
            "${sopt}"=*) printf '%s\n' "${fn#*=}"; return 0 ;;
        esac
    done
}

# parse arguments
preprocFolder=`getopt1 "--preprocfolder" $@`
processedFolder=`getopt1 "--processedfolder" $@`
PartialVolumeCorrection=`getopt1 "--pvcmethod" $@`
PVCFolder=`getopt1 "--pvcfolder" $@`
regFolder=`getopt1 "--regfolder" $@`
oxaslFolder=`getopt1 "--oxaslfolder" $@`
TempFolder=`getopt1 "--tempfolder" $@`
NameOfaslMRI=`getopt1 "--nameofasl" $@`
MultiDelay=`getopt1 "--multidelay" $@`
RegionAnalysis=`getopt1 "--regionanalysis" $@`
aslMRI2strTransf=`getopt1 "--asl2strtransf" $@`
Str2aslMRITransf=`getopt1 "--str2asltransf" $@`
aslMRI2StandardTransform=`getopt1 "--asl2stdtransf" $@`
Standard2aslMRITransform=`getopt1 "--std2asltransf" $@`
LogFile=`getopt1 "--logfile" $@`

log_SetPath "${LogFile}"

log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 3 "+                                                                        +"
log_Msg 3 "+                   START: Organization of the outputs                   +"
log_Msg 3 "+                                                                        +"
log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 2 "preprocFolder:$preprocFolder"
log_Msg 2 "processedFolder:$processedFolder"
log_Msg 2 "PartialVolumeCorrection:$PartialVolumeCorrection"
log_Msg 2 "PVCFolder:$PVCFolder"
log_Msg 2 "regFolder:$regFolder"
log_Msg 2 "oxaslFolder:$oxaslFolder"
log_Msg 2 "TempFolder:$TempFolder"
log_Msg 2 "NameOfaslMRI:$NameOfaslMRI"
log_Msg 2 "MultiDelay:$MultiDelay"
log_Msg 2 "RegionAnalysis:$RegionAnalysis"
log_Msg 2 "aslMRI2strTransf:$aslMRI2strTransf"
log_Msg 2 "Str2aslMRITransf:$Str2aslMRITransf"
log_Msg 2 "aslMRI2StandardTransform:$aslMRI2StandardTransform"
log_Msg 2 "Standard2aslMRITransform:$Standard2aslMRITransform"
log_Msg 2 "LogFile:$LogFile"
log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

#=====================================================================================
###                                Naming Conventions
#=====================================================================================

regPreFolderName="reg"
oxaslPreFolderName="oxford_asl"
dataProFolderName="data"
data2stdProFolderName="data2std"

#=====================================================================================
###                                  Setup PATHS
#=====================================================================================

regPreFolder=${preprocFolder}/${regPreFolderName}
oxaslPreFolder=${preprocFolder}/${oxaslPreFolderName}
dataProFolder=${processedFolder}/${dataProFolderName}
data2stdProFolder=${processedFolder}/${data2stdProFolderName}

if [ ! -d ${regPreFolder} ]; then mkdir ${regPreFolder}; fi
if [ ! -d ${dataProFolder} ]; then mkdir ${dataProFolder}; fi
if [ ! -d ${data2stdProFolder} ]; then mkdir ${data2stdProFolder}; fi

# copy an image only if it exists (some oxford_asl outputs depend on the acquisition, e.g. arrival time)
copy_if_exists()
{
    if [ `$FSLDIR/bin/imtest $1` = 1 ] ; then
        $FSLDIR/bin/imcp $1 $2
    fi
}

#=====================================================================================
###                                   DO WORK
#=====================================================================================

log_Msg 3 "Organizing registration folder"
cp ${regFolder}/${aslMRI2strTransf} ${regPreFolder}/${aslMRI2strTransf}
cp ${regFolder}/${Str2aslMRITransf} ${regPreFolder}/${Str2aslMRITransf}
$FSLDIR/bin/imcp ${regFolder}/${aslMRI2StandardTransform} ${regPreFolder}/${NameOfaslMRI}2std
$FSLDIR/bin/imcp ${regFolder}/${Standard2aslMRITransform} ${regPreFolder}/std2${NameOfaslMRI}

log_Msg 3 "Organizing data folder"
oxNative=${oxaslFolder}/native_space
oxStd=${oxaslFolder}/std_space

# CBF in native and standard space
$FSLDIR/bin/imcp ${oxNative}/perfusion_calib ${dataProFolder}/${NameOfaslMRI}
$FSLDIR/bin/imcp ${oxNative}/mask ${dataProFolder}/${NameOfaslMRI}_mask
$FSLDIR/bin/imcp ${oxStd}/perfusion_calib ${data2stdProFolder}/${NameOfaslMRI}2std

# Arrival time is only estimated with multiple PLDs/TIs (for single delay data it is a fixed value)
if [ $MultiDelay = "YES" ] ; then
    copy_if_exists ${oxNative}/arrival ${dataProFolder}/${NameOfaslMRI}_arrival
    copy_if_exists ${oxStd}/arrival ${data2stdProFolder}/${NameOfaslMRI}2std_arrival
fi

# Partial volume corrected GM/WM CBF (mLTS or BASIL)
if [ ! $PartialVolumeCorrection = "NONE" ] ; then
    $FSLDIR/bin/imcp ${PVCFolder}/${NameOfaslMRI}_pvc_gm ${dataProFolder}/${NameOfaslMRI}_pvc_gm
    $FSLDIR/bin/imcp ${PVCFolder}/${NameOfaslMRI}_pvc_wm ${dataProFolder}/${NameOfaslMRI}_pvc_wm
    $FSLDIR/bin/imcp ${PVCFolder}/${NameOfaslMRI}2std_pvc_gm ${data2stdProFolder}/${NameOfaslMRI}2std_pvc_gm
    $FSLDIR/bin/imcp ${PVCFolder}/${NameOfaslMRI}2std_pvc_wm ${data2stdProFolder}/${NameOfaslMRI}2std_pvc_wm
fi

# Region analysis tables (inputs of the ASL IDPs)
if [ "$RegionAnalysis" = "YES" ] && [ -d ${oxNative}/region_analysis ] ; then
    log_Msg 3 "Organizing region analysis tables"
    regionProFolder=${dataProFolder}/region_analysis
    if [ -d ${regionProFolder} ] ; then rm -r ${regionProFolder}; fi
    mkdir ${regionProFolder}
    cp ${oxNative}/region_analysis/*.csv ${regionProFolder}/
fi

log_Msg 3 "Keeping full oxford_asl output in ${oxaslPreFolder}"
mv ${oxaslFolder} ${oxaslPreFolder}

log_Msg 3 ""
log_Msg 3 "                     END: Organization of the outputs"
log_Msg 3 "                    END: `date`"
log_Msg 3 "=========================================================================="
log_Msg 3 "                             ===============                              "


################################################################################################
## Cleanup
################################################################################################
rm -rf ${regFolder}
rm -rf ${PVCFolder}
rmdir ${TempFolder} 2>/dev/null || true
