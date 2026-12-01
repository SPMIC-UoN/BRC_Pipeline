#!/bin/bash
# Last update: 26/11/2026

# Authors: Stefan Pszczolkowski, Ali-Reza Mohammadi-Nejad, & Stamatios N Sotiropoulos
#
# Copyright 2018 University of Nottingham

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
aslMRIrawFolder=`getopt1 "--aslmrirawfolder" $@`
OrigASLName=`getopt1 "--origaslname" $@`
NameOfaslMRI=`getopt1 "--nameofaslmri" $@`
SinChanT1Folder=`getopt1 "--sinchanfolder" $@`
biasT1Folder=`getopt1 "--biast1folder" $@`
dataT1Folder=`getopt1 "--datat1folder" $@`
regT1Folder=`getopt1 "--regt1folder" $@`
PartialVolumeCorrection=`getopt1 "--pvcmethod" $@`
aslMRI2strOutputTransform=`getopt1 "--owarp" $@`
str2aslMRIOutputTransform=`getopt1 "--oinwarp" $@`
aslMRI2StandardTransform=`getopt1 "--outasl2stdtrans" $@`
Standard2aslMRITransform=`getopt1 "--outstd2asltrans" $@`
oxaslFolder=`getopt1 "--oxaslfolder" $@`
PVCFolder=`getopt1 "--pvcfolder" $@`
regFolder=`getopt1 "--regfolder" $@`
TempFolder=`getopt1 "--tempfolder" $@`
preprocFolder=`getopt1 "--preprocfolder" $@`
processedFolder=`getopt1 "--processedfolder" $@`
ASLType=`getopt1 "--asltype" $@`
PLDs=`getopt1 "--plds" $@`
TIs=`getopt1 "--tis" $@`
Bolus=`getopt1 "--bolus" $@`
IAF=`getopt1 "--iaf" $@`
IBF=`getopt1 "--ibf" $@`
SliceDT=`getopt1 "--slicedt" $@`
MotionCorrection=`getopt1 "--mc" $@`
CalibMethod=`getopt1 "--cmethod" $@`
TR=`getopt1 "--tr" $@`
Cgain=`getopt1 "--cgain" $@`
RegionAnalysis=`getopt1 "--regionanalysis" $@`
superlevel=`getopt1 "--superlevel" $@`
Subject=`getopt1 "--subject" $@`
Start_Time=`getopt1 "--start" $@`
logFile=`getopt1 "--logfile" $@`

log_SetPath "${logFile}"

#=====================================================================================
###                                   DO WORK
#=====================================================================================

log_Msg 3 "CBF quantification and registration (oxford_asl)"
${BRC_PMRI_SCR}/Image_Quantification.sh \
              --inputasl=${aslMRIrawFolder}/${OrigASLName} \
              --inputm0=${aslMRIrawFolder}/${OrigASLName}_M0 \
              --outdir=${oxaslFolder} \
              --workingdir=${TempFolder} \
              --t1=${dataT1Folder}/T1_unbiased \
              --t1brain=${dataT1Folder}/T1_unbiased_brain \
              --sinchanfolder=${SinChanT1Folder} \
              --biast1folder=${biasT1Folder} \
              --t12std=${regT1Folder}/T1_2_std_warp_field \
              --asltype=${ASLType} \
              --plds=${PLDs} \
              --tis=${TIs} \
              --bolus=${Bolus} \
              --iaf=${IAF} \
              --ibf=${IBF} \
              --slicedt=${SliceDT} \
              --mc=${MotionCorrection} \
              --cmethod=${CalibMethod} \
              --tr=${TR} \
              --cgain=${Cgain} \
              --regionanalysis=${RegionAnalysis} \
              --pvcmethod=${PartialVolumeCorrection} \
              --logfile=${logFile}

log_Msg 3 "ASL to T1 transformations"
${BRC_PMRI_SCR}/ASL_2_T1_Registration.sh \
              --workingdir=${regFolder} \
              --oxaslfolder=${oxaslFolder} \
              --aslname=${NameOfaslMRI} \
              --wmpve=${SinChanT1Folder}/T1_pve_WM \
              --gmpve=${SinChanT1Folder}/T1_pve_GM \
              --pvcmethod=${PartialVolumeCorrection} \
              --superlevel=${superlevel} \
              --owarp=${aslMRI2strOutputTransform} \
              --oinwarp=${str2aslMRIOutputTransform} \
              --logfile=${logFile}

log_Msg 3 "Partial Volume Correction"
if [ ! $PartialVolumeCorrection = "NONE" ] ; then
    log_Msg 3 "Partial Volume Correction method: ${PartialVolumeCorrection}"
    ${BRC_PMRI_SCR}/Partial_Volume_Correction.sh \
                    --workingdir=${PVCFolder} \
                    --oxaslfolder=${oxaslFolder} \
                    --aslname=${NameOfaslMRI} \
                    --pvcmethod=${PartialVolumeCorrection} \
                    --regfolder=${regFolder} \
                    --logfile=${logFile}
else
    log_Msg 3 "NOT Performing Partial Volume Correction"
fi

log_Msg 3 "Standard space transformations"
${BRC_PMRI_SCR}/Apply_Registration.sh \
              --workingdir=${regFolder} \
              --pvcfolder=${PVCFolder} \
              --pvcmethod=${PartialVolumeCorrection} \
              --oxaslfolder=${oxaslFolder} \
              --aslname=${NameOfaslMRI} \
              --t12std=${regT1Folder}/T1_2_std_warp_field \
              --iwarp=${aslMRI2strOutputTransform} \
              --outasl2stdtrans=${aslMRI2StandardTransform} \
              --outstd2asltrans=${Standard2aslMRITransform} \
              --logfile=${logFile}

# More than one PLD/TI (comma separated list) means arrival time is estimated
case "${PLDs}${TIs}" in
    *,*) MultiDelay="YES" ;;
    *)   MultiDelay="NO" ;;
esac

log_Msg 3 "Organizing the outputs"
${BRC_PMRI_SCR}/Data_Organization.sh \
      --multidelay=${MultiDelay} \
      --regionanalysis=${RegionAnalysis} \
      --preprocfolder=${preprocFolder} \
      --processedfolder=${processedFolder} \
      --pvcmethod=${PartialVolumeCorrection} \
      --pvcfolder=${PVCFolder} \
      --regfolder=${regFolder} \
      --oxaslfolder=${oxaslFolder} \
      --tempfolder=${TempFolder} \
      --nameofasl=${NameOfaslMRI} \
      --asl2strtransf=${aslMRI2strOutputTransform} \
      --str2asltransf=${str2aslMRIOutputTransform} \
      --asl2stdtransf=${aslMRI2StandardTransform} \
      --std2asltransf=${Standard2aslMRITransform} \
      --logfile=${logFile}

END_Time="$(date -u +%s)"

${BRCDIR}/Show_version.sh \
      --showdiff="yes" \
      --start=${Start_Time} \
      --end=${END_Time} \
      --subject=${Subject} \
      --type=6 \
      --logfile=${logFile}

logDir="$(dirname "$logFile")"
touch "${logDir}/.ASL_SUCCESS"
